import {
  ATNetworkInfo,
  getBooleanFromRecord,
  getNumberFromRecord,
  getStringFromRecord,
  AT_LOCAL_EXTRA_KEY,
  ATCustomNetworkAdapter,
  ATAdapterLoadListener,
  ATAdapterShowListener,
  BaseAd,
  ATAdShowConfig,
  ATAdapterUtil,
  ATSDK,
  ATRewardVideoAdShowConfig,
  ATSplashAdShowConfig,
  AT_AD_FORMAT,
  AT_SERVER_EXTRA_KEY,
  ATAdapterC2SLoadListener,
  ATBiddingResult,
  AT_CURRENCY,
  ATInterstitialAdShowConfig,
  ATAdapterInitReq,
  getBundleInfo,
  isSplashClickAutoCloseEnabled,
  SplashCloseGuard,
  SplashDismissGuard
} from 'anythink_sdk';

import {
  CSJAdSdk,
  SDKConfig,
  SDKConfigBuilder,
  CSJCustomPrivacyController,
  CSJAdCreator,
  AdSlotBuilder,
  CSJRewardAd,
  CSJSplashAd,
  MediationConfigBuilder,
  AdLoadType,
  CSJSplashAdLoadParam,
  CSJSplashAdCloseType,
  AdSlot,
  CSJFeedAd,
  CSJNativeExpressAd,
  CSJFullAd,
  CSJSplashAdLoadListener,
  NativeExpressAdListener
} from '@csj/openadsdk/Index'
import { ATTTNetworkManager } from './ATTTNetworkManager';
import { ATTTConfig } from './ATTTConst';
import { display, UIContext, window } from '@kit.ArkUI';
import { ArrayList } from '@kit.ArkTS';
import { ATTTNativeAd } from './ATTTNativeAd';
import { ATTTExpressNativeAd } from './ATTTExpressNativeAd';
import { ATTTNativeExpressAd } from './ATTTNativeExpressAd';
import { ATTTBiddingNotice } from './ATTTBiddingNotice';
import { ATTTSplashAd } from './ATTTSplashAd';
import { ATTTBannerAd } from './ATTTBannerAd';
import { pickFlatJsonMediaExtra } from './ATTTMediaExtraUtil';

let mIsIniting = false;
let mInitingReqList = new ArrayList<ATAdapterInitReq>();

/** 并行 render 计数收束 */
class ATTTRenderBatchCoordinator {
  private pending: number;
  private finished: boolean = false;
  private failCode: number = 0;
  private failMsg: string = "";
  private watchdogId: number = -1;
  private readonly isC2S: boolean;
  private readonly logTag: string;
  private readonly onWaterfallDone: (failCode: number, failMsg: string) => void;
  private readonly onC2STimeout?: () => void;

  constructor(pendingTotal: number, timeoutMs: number, isC2S: boolean, logTag: string,
    onWaterfallDone: (failCode: number, failMsg: string) => void, onC2STimeout?: () => void) {
    this.pending = pendingTotal;
    this.isC2S = isC2S;
    this.logTag = logTag;
    this.onWaterfallDone = onWaterfallDone;
    this.onC2STimeout = onC2STimeout;
    this.watchdogId = setTimeout((): void => {
      this.onWatchdogTimeout();
    }, timeoutMs);
  }

  onItemSuccess(): void {
    this.pending--;
    this.tryFinishWaterfall();
  }

  onItemFail(code: number, msg: string): void {
    this.failCode = code;
    this.failMsg = msg;
    this.pending--;
    this.tryFinishWaterfall();
  }

  markC2SComplete(): void {
    this.finished = true;
    this.clearWatchdog();
  }

  private onWatchdogTimeout(): void {
    if (this.finished) {
      return;
    }
    if (this.isC2S) {
      this.finished = true;
      this.clearWatchdog();
      this.onC2STimeout?.();
      return;
    }
    if (this.pending <= 0) {
      this.tryFinishWaterfall();
      return;
    }
    ATAdapterUtil.logWarn(this.logTag, `render batch timeout >>> pending: ${this.pending}`);
    if (this.failMsg.length === 0) {
      this.failMsg = "ad render timeout.";
    }
    this.pending = 0;
    this.tryFinishWaterfall();
  }

  private tryFinishWaterfall(): void {
    if (this.finished || this.pending > 0) {
      return;
    }
    this.finished = true;
    this.clearWatchdog();
    if (!this.isC2S) {
      this.onWaterfallDone(this.failCode, this.failMsg);
    }
  }

  private clearWatchdog(): void {
    if (this.watchdogId >= 0) {
      clearTimeout(this.watchdogId);
      this.watchdogId = -1;
    }
  }
}

export class ATTTNetworkAdapter extends ATCustomNetworkAdapter {
  private readonly TAG: string = "ATTTNetworkAdapter";
  private readonly APP_ID_KEY: string = "app_id";
  private readonly SLOT_ID_KEY: string = "slot_id";
  private networkInfo: ATNetworkInfo = new ATNetworkInfo("csj");
  private posId: string = "";
  private layoutType: number = 0; //原生广告渲染方式,0=模板，1=自渲染
  private rewardAd?: CSJRewardAd;
  private splashAd?: CSJSplashAd;
  private splashShowWindowStage?: window.WindowStage;
  private csjSplashSubWindow?: window.Window;
  private splashSubWindowIdsBeforeShow: number[] = [];
  private splashCloseTimerId: number = -1;
  private pendingSplashCloseGuard?: SplashCloseGuard;
  private interFullAd?: CSJFullAd;
  private isC2SBidding: boolean = false;
  private biddingNotice?: ATTTBiddingNotice;
  private adFormat?: AT_AD_FORMAT;

  getNetworkInfo(): ATNetworkInfo {
    if (!this.networkInfo.networkVersion) {
      this.networkInfo.networkVersion = CSJAdSdk.getSDKVersion();
    }
    return this.networkInfo;
  }

  public initSDK(callback: (serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>,
    context?: Context | undefined, loadListener?: ATAdapterLoadListener | undefined) => void,
    serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>, context?: Context | undefined,
    loadListener?: ATAdapterLoadListener | undefined): void {
    this.initNetwork(callback, serverExtraMap, localExtraMap, context, loadListener);
  }

  public loadAd(adFormat: AT_AD_FORMAT, serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>,
    context?: Context | undefined, loadListener?: ATAdapterLoadListener | undefined): void {
    super.loadAd(adFormat, serverExtraMap, localExtraMap, context, loadListener);
    this.adFormat = adFormat;
    switch (adFormat) {
      case AT_AD_FORMAT.NATIVE:
        this.loadNativeAd(serverExtraMap, localExtraMap, context, loadListener);
        break;
      case AT_AD_FORMAT.BANNER:
        this.loadBannerAd(serverExtraMap, localExtraMap, context, loadListener);
        break;
      case AT_AD_FORMAT.SPLASH:
        this.loadSplashAd(serverExtraMap, localExtraMap, context, loadListener);
        break;
      case AT_AD_FORMAT.INTERSTITIAL:
        this.loadInterstitialAd(serverExtraMap, localExtraMap, context, loadListener);
        break;
      case AT_AD_FORMAT.REWARD_VIDEO:
        this.loadRewardAd(serverExtraMap, localExtraMap, context, loadListener);
        break;
    }
  }

  public loadBiddingAd(adFormat: AT_AD_FORMAT, serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>, context?: Context | undefined,
    listener?: ATAdapterC2SLoadListener | undefined): void {
    super.loadBiddingAd(adFormat, serverExtraMap, localExtraMap, context, listener);
    this.isC2SBidding = true;
    this.biddingNotice = new ATTTBiddingNotice();
    this.loadAd(adFormat, serverExtraMap, localExtraMap, context);
  }

  public loadInterstitialAd(serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>,
    context?: Context | undefined, loadListener?: ATAdapterLoadListener | undefined): void {
    this.initSDK(this.loadTTInterstitialAd, serverExtraMap, localExtraMap, context, loadListener);
    // this.notifyAdLoadFailed("", "Interstitial ad is not support.");
  }

  public loadNativeAd(serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>,
    context?: Context | undefined, loadListener?: ATAdapterLoadListener | undefined): void {
    this.initSDK(this.loadTTNativeAd, serverExtraMap, localExtraMap, context, loadListener);
  }

  public loadSplashAd(serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>,
    context?: Context | undefined, loadListener?: ATAdapterLoadListener | undefined): void {
    this.initSDK(this.loadTTSplashAd, serverExtraMap, localExtraMap, context, loadListener);
  }

  public loadRewardAd(serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>,
    context?: Context | undefined, loadListener?: ATAdapterLoadListener | undefined): void {
    this.initSDK(this.loadTTRewardAd, serverExtraMap, localExtraMap, context, loadListener);
  }

  public loadBannerAd(serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>,
    context?: Context | undefined, loadListener?: ATAdapterLoadListener | undefined): void {
    // this.notifyAdLoadFailed("", "Banner ad is not support.");
    this.initSDK(this.loadTTBannerAd, serverExtraMap, localExtraMap, context, loadListener);
  }

  public getSplashAdShowFunc(showListener?: ATAdapterShowListener | undefined): (adObj: Object,
    showConfig?: ATAdShowConfig | undefined) => void {
    const that = this;
    that.cancelCsjSplashCloseTask();
    if (this.splashAd) {
      const guard = showListener instanceof SplashCloseGuard ? showListener as SplashCloseGuard : new SplashCloseGuard(showListener);
      this.splashAd.setInteractionListener({
        onDidShow: () => {
          guard.onAdShow();
          ATAdapterUtil.logWarn(that.TAG, "开屏回调 - onDidShow")
        },

        onDidClose: (closeType: CSJSplashAdCloseType) => {
          ATAdapterUtil.logWarn(that.TAG, `开屏回调 - onDidClose 关闭原因：${closeType}`)
          const tkData = that.getAdTrackingData();
          if (tkData) {
            tkData.dismissType = SplashDismissGuard.mapCsjCloseType(closeType ? closeType.value : undefined);
          }
          that.cancelCsjSplashCloseTask();
          that.csjSplashSubWindow = undefined;
          that.splashAd = undefined
          guard.notifyCloseFromAdn();
        },

        onDidClick: () => {
          ATAdapterUtil.logWarn(that.TAG, "开屏回调 - onDidClick")
          guard.onAdClick();
          // ia_ca_close_sw=1：CSJ 不自动关 subWindow，延时 destroy + Guard 补 close
          if (isSplashClickAutoCloseEnabled(that.getAdSourceBean())) {
            that.scheduleCsjSplashSubWindowClose(guard);
          }
        },

        onVideoDidPlayFinish: () => {
          ATAdapterUtil.logWarn(that.TAG, "开屏回调 - onVideoDidPlayFinish")
          guard.onAdVideoPlayEnd();
        },
        onVideoDidPlayFail: (code: number, message: string) => {
          ATAdapterUtil.logWarn(that.TAG, "开屏回调 - onVideoDidPlayFail")
          guard.onAdVideoPlayFailed('' + code, "csj message:" + message);
        }
      });
    } else {
      ATAdapterUtil.logWarn('quin_log', `ad is not ready`);
      //直接抛出异常给到sdk的ATSplashAdView去处理
      throw new Error('ad is not ready');
    }
    ATAdapterUtil.logWarn('quin_log', `getSplashAdShowFunc() >>> called`);
    return (adObj: Object, showConfig?: ATAdShowConfig | undefined) => {
      that.splashShowWindowStage = (showConfig as ATSplashAdShowConfig)?.windowStage;
      that.csjSplashSubWindow = undefined;
      // show 前 await 快照：getSubWindow 为 WMS 查询，通常 <5ms，避免与 CSJ 建窗竞态
      that.snapshotSplashSubWindowIds().then(() => {
        showSplashAdView(adObj, showConfig);
        that.captureCsjSplashSubWindow();
      });
    };
  }

  private snapshotSplashSubWindowIds(): Promise<void> {
    // show 前记录已有 subWindow id，capture 时 diff 出 CSJ 新建窗
    this.splashSubWindowIdsBeforeShow = [];
    const windowStage = this.splashShowWindowStage;
    if (!windowStage) {
      return Promise.resolve();
    }
    return new Promise<void>((resolve) => {
      try {
        windowStage.getSubWindow().then((subWindows: window.Window[]) => {
          subWindows?.forEach((subWindow: window.Window) => {
            try {
              this.splashSubWindowIdsBeforeShow.push(subWindow.getWindowProperties().id);
            } catch (e) {
            }
          });
          resolve();
        }).catch((e: Object) => {
          ATAdapterUtil.logWarn(this.TAG, `snapshot subWindow failed: ${e}`);
          resolve();
        });
      } catch (e) {
        ATAdapterUtil.logWarn(this.TAG, `snapshot subWindow failed: ${e}`);
        resolve();
      }
    });
  }

  private captureCsjSplashSubWindow(): void {
    const windowStage = this.splashShowWindowStage;
    if (!windowStage) {
      return;
    }
    setTimeout(() => {
      try {
        windowStage.getSubWindow().then((subWindows: window.Window[]) => {
          subWindows?.forEach((subWindow: window.Window) => {
            try {
              const windowId = subWindow.getWindowProperties().id;
              const isNewWindow = !this.splashSubWindowIdsBeforeShow.includes(windowId);
              if (isNewWindow && !this.csjSplashSubWindow) {
                this.csjSplashSubWindow = subWindow;
                ATAdapterUtil.logWarn(this.TAG,
                  `capture csj splash subWindow, id=${windowId}, name=TTSplashScreenWindow`);
              }
            } catch (e) {
            }
          });
        }).catch((e: Object) => {
          ATAdapterUtil.logWarn(this.TAG, `capture subWindow failed: ${e}`);
        });
      } catch (e) {
        ATAdapterUtil.logWarn(this.TAG, `capture subWindow failed: ${e}`);
      }
    }, 100);
  }

  private cancelCsjSplashCloseTask(): void {
    if (this.splashCloseTimerId >= 0) {
      clearTimeout(this.splashCloseTimerId);
      this.splashCloseTimerId = -1;
    }
    this.pendingSplashCloseGuard = undefined;
  }

  private scheduleCsjSplashSubWindowClose(guard: SplashCloseGuard): void {
    // ia_ca_close_sw=1：延时 destroy CSJ subWindow，ADN 未必回调 onDidClose
    // 先标记 CLICKAD，避免 ADN 先 onDidClose 且无 closeType 时被 NORMAL 兜底盖掉
    guard.markSupplementClickAdDismiss();
    this.cancelCsjSplashCloseTask();
    this.pendingSplashCloseGuard = guard;
    this.splashCloseTimerId = setTimeout(() => {
      this.splashCloseTimerId = -1;
      const pendingGuard = this.pendingSplashCloseGuard;
      this.pendingSplashCloseGuard = undefined;
      this.destroyCsjSplashSubWindowByName(); // 销毁 CSJ 独立 subWindow
      this.splashAd = undefined;
      pendingGuard?.supplementCloseIfNeeded();
    }, ATTTConfig.CSJ_SPLASH_CLICK_CLOSE_DELAY_MS);
  }

  private destroyCsjSplashSubWindowByName(): void {
    const capturedWindow = this.csjSplashSubWindow;
    if (capturedWindow) {
      try {
        capturedWindow.destroyWindow();
        ATAdapterUtil.logWarn(this.TAG, `destroy captured csj splash subWindow success`);
      } catch (e) {
        ATAdapterUtil.logWarn(this.TAG, `destroy captured csj splash subWindow failed: ${e}`);
      }
      this.csjSplashSubWindow = undefined;
      return;
    }
    const windowStage = this.splashShowWindowStage;
    if (!windowStage) {
      return;
    }
    try {
      windowStage.getSubWindow().then((subWindows: window.Window[]) => {
        subWindows?.forEach((subWindow: window.Window) => {
          try {
            const windowId = subWindow.getWindowProperties().id;
            if (!this.splashSubWindowIdsBeforeShow.includes(windowId)) {
              subWindow.destroyWindow();
              ATAdapterUtil.logWarn(this.TAG, `destroy new csj splash subWindow, id=${windowId}`);
            }
          } catch (e) {
            ATAdapterUtil.logWarn(this.TAG, `destroy subWindow check failed: ${e}`);
          }
        });
      }).catch((e: Object) => {
        ATAdapterUtil.logWarn(this.TAG, `getSubWindow failed: ${e}`);
      });
    } catch (e) {
      ATAdapterUtil.logWarn(this.TAG, `destroy subWindow failed: ${e}`);
    }
  }

  public showInterstitialAd(context?: Context | undefined, showListener?: ATAdapterShowListener | undefined,
    showConfig?: ATAdShowConfig | undefined): void {
    if (!this.interFullAd) {
      showListener?.onAdVideoPlayFailed("", "The ad is null.");
      return;
    }
    let windowStage: Nullable<window.WindowStage> = undefined
    try {
      windowStage = (showConfig as ATInterstitialAdShowConfig)?.windowStage;
      if (!windowStage) {
        showListener?.onAdVideoPlayFailed("", "windowStage must not be null.");
        return;
      }
    } catch (e) {
    }
    this.interFullAd.setInteractionListener({
      onShow: (): void => {
        showListener?.onAdShow();
      },
      onSkip: (): void => {
        showListener?.onAdSkip();
      },
      onClick: (): void => {
        showListener?.onAdClick();
      },
      onClose: (): void => {
        showListener?.onAdClose();
      },
      onComplete: (): void => {
        showListener?.onAdVideoPlayEnd();
      }
    })
    this.interFullAd.showFullAd(windowStage);
  }

  public showRewardAd(context?: Context | undefined, showListener?: ATAdapterShowListener | undefined,
    showConfig?: ATAdShowConfig | undefined): void {
    if (!this.rewardAd) {
      showListener?.onAdVideoPlayFailed("", "ad is not ready.");
      return;
    }
    let windowStage: Nullable<window.WindowStage> = undefined
    try {
      windowStage = (showConfig as ATRewardVideoAdShowConfig)?.windowStage;
      if (!windowStage) {
        showListener?.onAdVideoPlayFailed("", "windowStage must not be null.");
        return;
      }
    } catch (e) {
    }

    const that = this;
    this.rewardAd.setInteractionListener({
      onShow: () => {
        showListener?.onAdShow();
        ATAdapterUtil.logWarn(that.TAG, "Callback --> onShow")
      },
      onSkip: () => {
        showListener?.onAdSkip();
        ATAdapterUtil.logWarn(that.TAG, "Callback --> onSkip")
      },
      onClick: () => {
        showListener?.onAdClick();
        ATAdapterUtil.logWarn(that.TAG, "Callback --> onClick")
      },
      onClose: () => {
        showListener?.onAdClose();
        ATAdapterUtil.logWarn(that.TAG, "Callback --> onClose")
      },
      onComplete: () => {
        showListener?.onAdVideoPlayEnd();
        ATAdapterUtil.logWarn(that.TAG, "Callback --> onComplete")
      },
      onRewardArrived: (isVerify, rewardType, extraInfo) => {
        if (isVerify) {
          showListener?.onAdReward();
        }
        ATAdapterUtil.logWarn(that.TAG, `Callback --> onRewardArrived ${isVerify} ; ${rewardType} ; ${extraInfo}`)
      }
    });
    this.rewardAd.showRewardAd(windowStage);
  }

  private getPosId(serverExtraMap: Record<string, Object>) {
    try {
      return serverExtraMap[this.SLOT_ID_KEY] as string;
    } catch (e) {
    }
    return "";
  }

  private checkLoadParams(serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>): boolean {
    let adPosId = this.getPosId(serverExtraMap);
    this.networkInfo.networkPlacementId = adPosId;
    this.networkInfo.networkVersion = CSJAdSdk.getSDKVersion();
    this.posId = adPosId;
    ATAdapterUtil.logWarn(this.TAG, `checkLoadParams() >>> adPosId: ${adPosId}`);
    if (!adPosId) {
      this.notifyAdLoadFailed("", "ad_pos_id is illegal.");
      return false;
    }
    return true;
  }

  private initNetwork = (callback: (serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>, context?: Context | undefined, loadListener?: ATAdapterLoadListener) => void,
    serverExtraMap: Record<string, object | string | number>,
    localExtraMap: Record<string, object | string | number>, context?: Context | undefined,
    loadListener?: ATAdapterLoadListener) => {
    if (CSJAdSdk.isSdkReady()) {
      callback(serverExtraMap, localExtraMap, context, loadListener);
      return;
    }
    let appId = getStringFromRecord(serverExtraMap, this.APP_ID_KEY);
    if (!appId) {
      this.notifyAdLoadFailed("", "AppId must be not null or empty.");
      return;
    }
    if (!context) {
      this.notifyAdLoadFailed("", "context must not be null.");
      return;
    }
    if (mIsIniting) {
      const result =
        new ATAdapterInitReq(callback, serverExtraMap, localExtraMap, context, loadListener, this.notifyAdLoadFailed);
      mInitingReqList.add(result);
      return;
    }
    mIsIniting = true;
    const result =
      new ATAdapterInitReq(callback, serverExtraMap, localExtraMap, context, loadListener, this.notifyAdLoadFailed);
    mInitingReqList.add(result);

    let appName = getBundleInfo()?.name ?? "";
    let isDebug = ATSDK.getConfiguration()?.networkLogDebug ?? false;
    ATAdapterUtil.logWarn(this.TAG, `initNetwork() >>> appId: ${appId}, appName: ${appName}, isDebug: ${isDebug}`);
    //隐私信息设置
    let controller: Nullable<CSJCustomPrivacyController> = ATTTNetworkManager.mController;
    let adConfigBuilder = new SDKConfigBuilder()
    if (controller) {
      adConfigBuilder.customController(controller);
    }
    // 聚合功能设置：有 setMediationConfigBuilder 用用户配置，否则默认 useMediation(true)
    let mediationConfigBuilder: Nullable<MediationConfigBuilder> = ATTTNetworkManager.mMediationConfigBuilder;
    if (mediationConfigBuilder) {
      adConfigBuilder.setMediationConfig(mediationConfigBuilder.build());
    } else {
      adConfigBuilder.setMediationConfig(
        new MediationConfigBuilder()
          .useMediation(true)
          .build()
      );
    }
    // 创建SDKConfig对象
    let config: SDKConfig = adConfigBuilder
      .appId(appId)
      .appName(appName)
      .allowShowNotify(ATTTNetworkManager.mShowNotify)
      .debug(isDebug)
      .build()
    // 初始化SDK
    CSJAdSdk.init(context, config); //context类型必须为UIAbility，否则可能存在展示异常场景
    // 启动SDK
    CSJAdSdk.start().then((result) => {
      let isStartSuccess = (result.code == 0)
      ATAdapterUtil.logWarn(this.TAG, `initNetwork() >>> isStartSuccess: ${isStartSuccess}, msg: ${result.msg}, mediation: ${config.getMediationConfig()?.getUseMediation()}`)
      if (isStartSuccess) {
        // callback(serverExtraMap, localExtraMap, context, loadListener);
        for (let initResult of mInitingReqList) {
          if (initResult.loadCallback) {
            initResult.loadCallback(initResult.serverExtraMap, initResult.localExtraMap, initResult.context,
              initResult.loadListener);
          }
        }
      } else {
        for (let initResult of mInitingReqList) {
          if (initResult.initFailedCallback) {
            initResult.initFailedCallback(result.code, result.msg);
          }
        }
        // that.notifyAdLoadFailed(result.code, result.msg)
      }
      mIsIniting = false;
      mInitingReqList.clear();
    });
  }
  private loadTTSplashAd = (serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>, context?: Context | undefined,
    loadListener?: ATAdapterLoadListener): void => {
    // 兼容7.x csj: 新入参数UI CONTEXT
    const uiContextObj = serverExtraMap[AT_SERVER_EXTRA_KEY.UI_CONTEXT];
    if (!(uiContextObj instanceof UIContext)) {
      this.notifyAdLoadFailed("", "UIContext must not be null.");
      return;
    }

    try {
      if (!this.checkLoadParams(serverExtraMap, localExtraMap)) {
        return;
      }

      //设置超时时长
      let timeout = getNumberFromRecord(localExtraMap, ATTTConfig.AD_REQ_TIMEOUT_KEY);
      if (timeout <= 0) {
        timeout = getNumberFromRecord(serverExtraMap, AT_SERVER_EXTRA_KEY.AD_REQ_TIMEOUT);
      }
      ATAdapterUtil.logWarn(this.constructor.name, `loadTTSplashAd() >>> posId: ${this.posId}, timeout: ${timeout}`);
      let adCreator: CSJAdCreator = CSJAdSdk.getAdCreator()
      let adSlotBuilder = this.getAdSlotBuilder(serverExtraMap, localExtraMap);
      // 创建⼴告请求参数
      const that = this;
      const listener: CSJSplashAdLoadListener = {
        onAdLoaded: (splashAd: CSJSplashAd) => {
          ATAdapterUtil.logWarn(that.TAG, `onAdLoaded() >>> posId: ${that.posId}`);
          loadListener?.onAdDataLoaded();
        },
        onError: (code: number, message: string) => {
          // 开屏加载失败
          ATAdapterUtil.logWarn(that.TAG, `onError() >>> posId: ${that.posId}, code: ${code}, message: ${message}`);
          that.notifyAdLoadFailed(code, message);
        },
        onRenderSuccess: (splashAd: CSJSplashAd): void => {
          that.splashAd = splashAd;
          const atSplashAd = new ATTTSplashAd(splashAd);
          if (that.isC2SBidding) {
            if (that.biddingNotice) {
              that.biddingNotice.csjSplashAd = splashAd;
            }
            that.notifyAdLoadSuccess(that.createBiddingResult(splashAd.getMediaExtraInfo()),
              [atSplashAd]);
          } else {
            that.notifyAdLoadSuccess(undefined, [atSplashAd]);
          }
        },
        onRenderFail: (code: number, message: string): void => {
          ATAdapterUtil.logWarn(that.TAG, `onError() >>> posId: ${that.posId}, code: ${code}, message: ${message}`);
          that.notifyAdLoadFailed(code, message);
        }
      };
      const adSlot = adSlotBuilder.build();
      let loadParam: CSJSplashAdLoadParam = new CSJSplashAdLoadParam(adSlot, listener, uiContextObj);
      if (timeout > 0) {
        loadParam = new CSJSplashAdLoadParam(adSlot, listener, uiContextObj, timeout);
      }
      // 加载开屏⼴告
      adCreator.loadSplashAd(loadParam);
    } catch (e) {
      this.notifyAdLoadFailed("", e);
    }
  }
  private loadTTRewardAd = (serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>, context?: Context | undefined,
    loadListener?: ATAdapterLoadListener): void => {
    try {
      if (!this.checkLoadParams(serverExtraMap, localExtraMap)) {
        return;
      }
      let adCreator: CSJAdCreator = CSJAdSdk.getAdCreator()

      const that = this;
      adCreator.loadRewardAd(this.getAdSlotBuilder(serverExtraMap, localExtraMap).build(), {
        onAdLoaded: (rewardAd: CSJRewardAd) => {
          loadListener?.onAdDataLoaded();
          that.rewardAd = rewardAd;
          that.mergeCsjMediaExtraToNetwork(rewardAd.getMediaExtraInfo());
        },
        onAdCached: () => {
          if (that.rewardAd) {
            that.mergeCsjMediaExtraToNetwork(that.rewardAd.getMediaExtraInfo());
            if (that.isC2SBidding) {
              if (that.biddingNotice) {
                that.biddingNotice.csjRewardAd = that.rewardAd;
              }
              that.notifyAdLoadSuccess(that.createBiddingResult(that.rewardAd.getMediaExtraInfo()));
            } else {
              that.notifyAdLoadSuccess();
            }
          } else {
            that.notifyAdLoadFailed("", "rewardAd was null.");
          }
        },
        onError: (code: number, message: string) => {
          that.notifyAdLoadFailed(code, message);
        }
      })
    } catch (e) {
      this.notifyAdLoadFailed("", e);
    }
  }
  private loadTTNativeAd = (serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>, context?: Context | undefined,
    loadListener?: ATAdapterLoadListener): void => {
    try {
      if (!this.checkLoadParams(serverExtraMap, localExtraMap)) {
        return;
      }
      this.layoutType = getNumberFromRecord(serverExtraMap, "layout_type", 0); //1：self-rendering  0：native express
      if (this.layoutType == 1) {
        this.loadSelfRenderAd(serverExtraMap, localExtraMap, context, loadListener);
      } else {
        this.loadExpressAd(serverExtraMap, localExtraMap, context, loadListener);
      }
    } catch (e) {
      this.notifyAdLoadFailed("", e);
    }
  }
  private loadTTInterstitialAd = (serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>, context?: Context | undefined,
    loadListener?: ATAdapterLoadListener): void => {
    try {
      if (!this.checkLoadParams(serverExtraMap, localExtraMap)) {
        return;
      }
      let adCreator = CSJAdSdk.getAdCreator();
      let adSlot = this.getAdSlotBuilder(serverExtraMap, localExtraMap).build()
      const that = this;
      adCreator.loadFullAd(adSlot, {
        onAdLoaded: (fullAd: CSJFullAd): void => {
          loadListener?.onAdDataLoaded();
        },
        onAdCached: (fullAd: CSJFullAd): void => {
          that.interFullAd = fullAd;
          if (that.isC2SBidding) {
            if (that.biddingNotice) {
              that.biddingNotice.csjInterAd = fullAd;
            }
            that.notifyAdLoadSuccess(that.createBiddingResult(fullAd.getMediaExtraInfo()));
          } else {
            that.notifyAdLoadSuccess()
          }
        },
        onError: (code: number, message: string): void => {
          that.notifyAdLoadFailed(code, message);
        }
      });
    } catch (e) {
      this.notifyAdLoadFailed("", e);
    }
  }

  private collectLoadedBaseAds(baseAds: BaseAd[]): BaseAd[] {
    const loadedAds: BaseAd[] = [];
    for (let i = 0; i < baseAds.length; i++) {
      if (baseAds[i]) {
        loadedAds.push(baseAds[i]);
      }
    }
    return loadedAds;
  }

  private resolveAdReqTimeoutMs(serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>): number {
    let timeout = getNumberFromRecord(localExtraMap, ATTTConfig.AD_REQ_TIMEOUT_KEY);
    if (timeout <= 0) {
      timeout = getNumberFromRecord(serverExtraMap, AT_SERVER_EXTRA_KEY.AD_REQ_TIMEOUT);
    }
    if (timeout <= 0) {
      timeout = 15000;
    }
    return timeout;
  }

  /** 异步 render 收束：有成功项则 success，否则 fail（baseAds 里仅 success 写入项） */
  private notifyRenderBatchLoadResult(baseAds: BaseAd[], failCode: number, failMsg: string): void {
    const loadedAds = this.collectLoadedBaseAds(baseAds);
    if (loadedAds.length > 0) {
      this.notifyAdLoadSuccess(undefined, loadedAds);
    } else {
      const msg = failMsg.length > 0 ? failMsg : "ad render failed.";
      this.notifyAdLoadFailed(failCode, msg);
    }
  }

  /** Feed 的 ExpressRenderListener 只有 onRenderSuccess，无失败回调时需依赖 watchdog。 */
  private createRenderBatchCoordinator(pendingTotal: number, timeoutMs: number, isC2S: boolean,
    onWaterfallDone: (failCode: number, failMsg: string) => void,
    onC2STimeout?: () => void): ATTTRenderBatchCoordinator {
    return new ATTTRenderBatchCoordinator(pendingTotal, timeoutMs, isC2S, this.TAG, onWaterfallDone,
      onC2STimeout);
  }

  private loadSelfRenderAd(serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>, context?: Context | undefined,
    loadListener?: ATAdapterLoadListener) {
    //是否支持模板渲染
    const isSupportRenderControl = getBooleanFromRecord(localExtraMap, ATTTConfig.SUPPORT_RENDER_CONTROL_KEY);
    const uiContextObj = serverExtraMap[AT_SERVER_EXTRA_KEY.UI_CONTEXT];
    if (isSupportRenderControl && !(uiContextObj instanceof UIContext)) {
      this.notifyAdLoadFailed("", "UIContext must not be null.");
      return;
    }
    const that = this;
    let adCreator = CSJAdSdk.getAdCreator()
    let adSlot: AdSlot = this.getAdSlotBuilder(serverExtraMap, localExtraMap)
      .setSupportRenderControl(isSupportRenderControl)
      .build();
    adCreator.loadFeedAd(adSlot, {
      onError(code: number, message: string): void {
        that.notifyAdLoadFailed(code, message);
      },
      onFeedAdLoad(ads: ArrayList<CSJFeedAd>): void {
        loadListener?.onAdDataLoaded();
        if (ads && ads.length > 0) {
          const baseAds: BaseAd[] = [];
          let renderBatch: ATTTRenderBatchCoordinator | undefined = undefined;
          if (isSupportRenderControl) {
            const renderTimeoutMs = that.resolveAdReqTimeoutMs(serverExtraMap, localExtraMap);
            renderBatch = that.createRenderBatchCoordinator(
              ads.length,
              renderTimeoutMs,
              that.isC2SBidding,
              (failCode: number, failMsg: string): void => {
                that.notifyRenderBatchLoadResult(baseAds, failCode, failMsg);
              },
              (): void => {
                that.notifyAdLoadFailed(0, "ad render timeout.");
              }
            );
          }
          for (let i = 0; i < ads.length; i++) {
            const ad = ads[i];
            if (isSupportRenderControl) {
              // ExpressRenderListener 无 onRenderFail，失败/无回调由 renderBatch watchdog 处理
              ad.setExpressRenderListener({
                onRenderSuccess: (width: number, height: number, isExpress: boolean) => {
                  ATAdapterUtil.logWarn(that.TAG,
                    `onRenderSuccess() >>> width: ${width}, height: ${height}, isExpress: ${isExpress}`);
                  if (ad.isExpressAd()) {
                    baseAds[i] = new ATTTNativeExpressAd(ad);
                  } else {
                    baseAds[i] = new ATTTNativeAd(ad, localExtraMap, serverExtraMap);
                  }
                  if (that.isC2SBidding) {
                    renderBatch?.markC2SComplete();
                    if (that.biddingNotice) {
                      that.biddingNotice.csjFeedAd = ad;
                    }
                    that.notifyAdLoadSuccess(that.createBiddingResult(ad.getMediaExtraInfo()), baseAds);
                  } else {
                    renderBatch?.onItemSuccess();
                  }
                }
              });
              const uiContextObj = serverExtraMap[AT_SERVER_EXTRA_KEY.UI_CONTEXT];
              if (uiContextObj instanceof UIContext) {
                ad.render(uiContextObj as UIContext);
              }
              if (that.isC2SBidding) {
                break;
              }
            } else {
              baseAds[i] = new ATTTNativeAd(ad, localExtraMap, serverExtraMap);
            }
          }
          //非模板渲染才在这里回调
          if (!isSupportRenderControl) {
            if (that.isC2SBidding) {
              try {
                const ad = baseAds[0].getAdObj() as CSJFeedAd;
                if (that.biddingNotice) {
                  that.biddingNotice.csjFeedAd = ad;
                }
                that.notifyAdLoadSuccess(that.createBiddingResult(ad.getMediaExtraInfo()), baseAds);
              } catch (e) {
                that.notifyAdLoadFailed('', e);
              }
            } else {
              that.notifyAdLoadSuccess(undefined, baseAds);
            }
          }
        } else {
          that.notifyAdLoadFailed("", "ad is empty.");
        }
      }
    })
  }

  private loadExpressAd(serverExtraMap: Record<string, Object>, localExtraMap: Record<string, Object>,
    context: Context | undefined, loadListener: ATAdapterLoadListener | undefined) {
    const uiContextObj = serverExtraMap[AT_SERVER_EXTRA_KEY.UI_CONTEXT];
    if (!(uiContextObj instanceof UIContext)) {
      this.notifyAdLoadFailed("", "UIContext must not be null.");
      return;
    }
    const that = this;
    let adCreator = CSJAdSdk.getAdCreator()
    let adSlot: AdSlot = this.getAdSlotBuilder(serverExtraMap, localExtraMap).build();
    let listener: NativeExpressAdListener = {
      onError: (code: number, message: string) => {
        that.notifyAdLoadFailed(code, message);
      },
      onNativeExpressAdLoad: (ads: ArrayList<CSJNativeExpressAd>) => {
        if (ads && ads.length > 0) {
          const baseAds: BaseAd[] = [];
          if (that.isC2SBidding) {
            //c2s
            const ad = ads[0];
            const expressAd = that.createExpressAd(ad);
            baseAds[0] = expressAd;
            expressAd.setRenderListener((code: number, msg: string) => {
              this.notifyAdLoadFailed(code, msg);
            }, (width: number, height: number) => {
              if (that.biddingNotice) {
                that.biddingNotice.csjNativeExpressAd = ad;
              }
              that.notifyAdLoadSuccess(that.createBiddingResult(ad.getMediaExtraInfo()), baseAds);
            });
            expressAd.startRender(uiContextObj);
          } else {
            const renderTimeoutMs = that.resolveAdReqTimeoutMs(serverExtraMap, localExtraMap);
            const renderBatch = that.createRenderBatchCoordinator(
              ads.length,
              renderTimeoutMs,
              false,
              (failCode: number, failMsg: string): void => {
                that.notifyRenderBatchLoadResult(baseAds, failCode, failMsg);
              }
            );
            for (let i = 0; i < ads.length; i++) {
              const ad = ads[i];
              const nativeAd = that.createExpressAd(ad);
              nativeAd.setRenderListener((code: number, msg: string) => {
                renderBatch.onItemFail(code, msg);
              }, (width: number, height: number) => {
                baseAds[i] = nativeAd;
                renderBatch.onItemSuccess();
              });
              nativeAd.startRender(uiContextObj);
            }
          }
        } else {
          that.notifyAdLoadFailed("", "ad is empty.");
        }
      }
    }
    if (this.adFormat == AT_AD_FORMAT.NATIVE) {
      adCreator.loadExpressFeedAd(adSlot, listener);
    } else {
      adCreator.loadBannerAd(adSlot, listener);
    }
  }

  private loadTTBannerAd = (serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>, context?: Context | undefined,
    loadListener?: ATAdapterLoadListener): void => {
    try {
      if (!this.checkLoadParams(serverExtraMap, localExtraMap)) {
        return;
      }
      this.loadExpressAd(serverExtraMap, localExtraMap, context, loadListener);
    } catch (e) {
      this.notifyAdLoadFailed("", e);
    }
  }

  private getAdCount(serverExtraMap: Record<string, Object>): number {
    return getNumberFromRecord(serverExtraMap, AT_SERVER_EXTRA_KEY.AD_REQUEST_COUNT, 1);
  }

  /** 对齐 Android TT onRewardVideoAdLoad：getMediaExtraInfo → networkExtraMap */
  private mergeCsjMediaExtraToNetwork(mediaExtra?: Map<string, object>): void {
    if (!mediaExtra) {
      return;
    }
    mediaExtra.forEach((value: object, key: string) => {
      this.networkInfo.networkExtraMap[key] = value;
    });
  }

  private createBiddingResult(ttExtraMap: Map<string, object>,) {
    let price: number = 0.0;
    try {
      const priceNumber = Number(ttExtraMap.get('price'));
      price = priceNumber.valueOf();
    } catch (e) {
    }
    let biddingResult: Nullable<ATBiddingResult>
    if (price <= 0) {
      biddingResult = ATBiddingResult.createFail("", `The price(${price}) is less than or equal to 0.`);
    } else {
      biddingResult = ATBiddingResult.createSuccess(price, AT_CURRENCY.RMB_CENT, this.biddingNotice);
    }
    return biddingResult;
    // ATAdapterUtil.logWarn(this.TAG, `adPosId: ${this.posId}, price: ${price}`);
    // return ATBiddingResult.createSuccess(price, AT_CURRENCY.RMB_CENT, this.biddingNotice);
  }

  private createExpressAd(nativeExpressAd: CSJNativeExpressAd) {
    if (this.adFormat == AT_AD_FORMAT.NATIVE) {
      return new ATTTExpressNativeAd(nativeExpressAd);
    } else {
      return new ATTTBannerAd(nativeExpressAd);
    }
  }

  private getAdSlotBuilder(serverExtraMap: Record<string, Object>,
    localExtraMap: Record<string, Object>): AdSlotBuilder {
    let adSlotBuilder = new AdSlotBuilder()
      .setCodeId(this.posId);
    switch (this.adFormat) {
      case AT_AD_FORMAT.REWARD_VIDEO:
        let userServerExtraData = getStringFromRecord(serverExtraMap, AT_LOCAL_EXTRA_KEY.USER_CUSTOM_DATA);
        if (userServerExtraData) {
          adSlotBuilder.setUserData(userServerExtraData);
        }
        let rewardName = getStringFromRecord(localExtraMap, ATTTConfig.REWARD_NAME_KEY);
        let rewardAmount = getNumberFromRecord(localExtraMap, ATTTConfig.REWARD_AMOUNT_KEY);
        if (rewardName) {
          adSlotBuilder.setRewardName(rewardName);
        }
        if (rewardAmount) {
          adSlotBuilder.setRewardAmount(rewardAmount);
        }
        break;
      case AT_AD_FORMAT.SPLASH:
        //设置广告宽高
        let width = getNumberFromRecord(localExtraMap, AT_LOCAL_EXTRA_KEY.AD_WIDTH);
        let height = getNumberFromRecord(localExtraMap, AT_LOCAL_EXTRA_KEY.AD_HEIGHT);
        if (width > 0) {
          width = width
        } else {
          let screen = display.getDefaultDisplaySync();
          width = px2vp(screen.width);
        }
        if (height > 0) {
          height = height
        } else {
          let screen = display.getDefaultDisplaySync();
          height = px2vp(screen.height);
        }
        ATAdapterUtil.logWarn(this.constructor.name,
          `getAdSlotBuilder() >>> posId: ${this.posId}, width: ${width}, height: ${height}`);
        adSlotBuilder.setAcceptSize(width, height);
        break;
      case AT_AD_FORMAT.NATIVE:
        //设置广告宽高
        let adWidth = getNumberFromRecord(localExtraMap, AT_LOCAL_EXTRA_KEY.AD_WIDTH, -1);
        let adHeight = getNumberFromRecord(localExtraMap, AT_LOCAL_EXTRA_KEY.AD_HEIGHT, -1);
        if (adWidth < 0) {
          adWidth = 350;
        }
        if (adHeight < 0) {
          adHeight = 0;
        }
        let adCount = this.getAdCount(serverExtraMap);
        if (adCount > 3) {
          adCount = 3;
        }
        adSlotBuilder.setAcceptSize(adWidth, adHeight);
        adSlotBuilder.setAdCount(adCount);
        ATAdapterUtil.logWarn(this.constructor.name, `getAdSlotBuilder() >>> posId: ${this.posId}, adCount:${adCount}, width: ${adWidth}, height: ${adHeight}`);
        break;
      case AT_AD_FORMAT.BANNER:
        //设置广告宽高
        let bannerAdWidth = getNumberFromRecord(localExtraMap, AT_LOCAL_EXTRA_KEY.AD_WIDTH);
        let bannerAdHeight = getNumberFromRecord(localExtraMap, AT_LOCAL_EXTRA_KEY.AD_HEIGHT);
        if (bannerAdWidth <= 0 || bannerAdHeight <= 0) {
          try {
            const size = getStringFromRecord(serverExtraMap, "size");
            const sizeArrays = size.split("x");
            if (sizeArrays.length > 1) {
              bannerAdWidth = Number(sizeArrays[0]);
              bannerAdHeight = Number(sizeArrays[1]);
            }
          } catch (e) {
          }
          ATAdapterUtil.logWarn(this.TAG, `getAdSlotBuilder() >>> server bannerAdWidth: ${bannerAdWidth}, bannerAdHeight: ${bannerAdHeight}`);
          if (bannerAdWidth <= 0) {
            bannerAdWidth = 300;
          } else {
            bannerAdWidth = bannerAdWidth / 2;
          }
          if (bannerAdHeight <= 0) {
            bannerAdHeight = 45;
          } else {
            bannerAdHeight = bannerAdHeight / 2;
          }
        }
        ATAdapterUtil.logWarn(this.TAG, `getAdSlotBuilder() >>> csj bannerAdWidth: ${bannerAdWidth}, bannerAdHeight: ${bannerAdHeight}`);
        adSlotBuilder.setAcceptSize(bannerAdWidth, bannerAdHeight);
        break;
    }

    const isAutoPlay = localExtraMap[ATTTConfig.IS_AUTO_PLAY_KEY];
    if (isAutoPlay !== undefined && isAutoPlay !== null) {
      adSlotBuilder.setAutoPlay(getBooleanFromRecord(localExtraMap, ATTTConfig.IS_AUTO_PLAY_KEY));
    } else if (serverExtraMap['video_autoplay'] !== undefined && serverExtraMap['video_autoplay'] !== null) {
      adSlotBuilder.setAutoPlay(getNumberFromRecord(serverExtraMap, 'video_autoplay', 0) === 1);
    }
    const mediaExtra = pickFlatJsonMediaExtra(
      getStringFromRecord(localExtraMap, ATTTConfig.MEDIA_EXTRA_KEY),
      getStringFromRecord(localExtraMap, AT_LOCAL_EXTRA_KEY.USER_CUSTOM_DATA),
    );
    if (mediaExtra) {
      adSlotBuilder.setMediaExtra(mediaExtra);
    }
    try {
      let obj = localExtraMap[ATTTConfig.AD_LOAD_TYPE_KEY];
      if (obj instanceof AdLoadType) {
        adSlotBuilder.setAdLoadType(obj as AdLoadType);
      }
    } catch (e) {
    }
    return adSlotBuilder;
  }
}

function showSplashAdView(adObj: Object, showConfig?: ATAdShowConfig | undefined) {
  //如何调用普通函数
  ATAdapterUtil.logWarn('ATTTNetworkAdapter', `showSplashAdView() >>> adObj: ${adObj}`);
  const config = showConfig as ATSplashAdShowConfig;
  (adObj as CSJSplashAd)?.showSplashAd(config?.windowStage, config?.bottomViewBuilder,
    config?.customCloseBtnBuilder
  )
}
