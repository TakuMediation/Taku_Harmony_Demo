import { CSJArrayList, CSJConstant, CSJFeedAd, CSJNativeAd } from "@csj/openadsdk";
import { ATAdAppInfo, ATAdapterUtil, ATAdImage, ATMaterialType, ATNativeAdType,
  ATNativePrepareInfo,
  CustomNativeAd } from "anythink_sdk";

export class ATTTNativeAd extends CustomNativeAd {
  private readonly TAG: string = "ATTTNativeAd";
  private nativeAd: CSJFeedAd;
  private localExtraMap: Record<string, Object>;
  private serverExtraMap: Record<string, Object>;

  getNativeAdType(): ATNativeAdType {
    return ATNativeAdType.SELF_RENDER;
  }

  getAdObj(): Nullable<Object> {
    return this.nativeAd;
  }

  getAdShowFunc(): (adObj: Object) => void {
    return buildVideoView;
  }

  constructor(nativeAd: CSJFeedAd, localExtraMap: Record<string, Object>, serverExtraMap: Record<string, Object>) {
    super();
    this.serverExtraMap = serverExtraMap;
    this.localExtraMap = localExtraMap;
    this.nativeAd = nativeAd;
    this.initAdInfos();
    this.initAdListener();
  }

  private initAdInfos() {
    const ad = this.nativeAd;
    this.adTitle = ad.getTitle();
    this.adDesc = ad.getDescription();
    // this.adIconRs = ad.getIcon()?.getImageUrl();
    this.adIconUrl = ad.getIcon()?.getImageUrl();
    const adLogo = ad.getAdLogo();
    if (typeof adLogo === 'string') {
      this.adChoiceUrl = adLogo;
    } else {
      this.adChoiceRs = adLogo;
    }
    this.adCTA = ad.getButtonText();
    this.adFrom = ad.getSource();
    //主图
    const imageList = ad.getImageList();
    if (imageList && imageList.length > 0) {
      this.adMainImageUrl = imageList[0]?.getImageUrl();
      this.imageUrlList = [];
      this.imageList = [];
      for (let i = 0; i < imageList.length; i++) {
        const csjImage = imageList[i];
        this.imageUrlList[i] = csjImage.getImageUrl();
        this.imageList[i] = new ATAdImage(csjImage.getWidth(), csjImage.getHeight(), csjImage.getImageUrl());
      }
    }
    //素材类型
    let materialType: ATMaterialType;
    switch (ad.getImageMode()) {
      case CSJConstant.IMAGE_MODE_VIDEO:
      case CSJConstant.IMAGE_MODE_VIDEO_VERTICAL:
        materialType = ATMaterialType.VIDEO;
        break;
      default:
        materialType = ATMaterialType.IMAGE;
        break;
    }
    this.materialType = materialType;
    this.adAppInfo = new ATTTAppInfo(ad);
  }

  private initAdListener() {
    const that = this;
    this.nativeAd.setAdInteractionListener({
      onAdClicked(ad: CSJNativeAd): void {
        //⼴告被⽤户点击普通区域回调，如标题，描述等
        ATAdapterUtil.logWarn(that.TAG, "onAdClicked......");
        that.adEventListener?.onAdClick();
      },
      onAdCreativeClick(ad: CSJNativeAd): void {
        //⼴告被⽤户点击创意区域回调，如下载button
        ATAdapterUtil.logWarn(that.TAG, "onAdCreativeClick......");
        that.adEventListener?.onAdClick(); //点击创意区域回调，需不需要额外回调
      },
      onAdShow(ad: CSJNativeAd): void {
        ATAdapterUtil.logWarn(that.TAG, "onAdShow......");
        that.adEventListener?.onAdShow();
      }
    });
    this.nativeAd.setDislikeCallback({
      /**
       * dislike show
       */
      onShow: () => {
        ATAdapterUtil.logWarn(that.TAG, "dislike......show");
      },

      /**
       * @param position 选择的位置
       * @param value 选择的内容
       * @param enforceRemove 是否强制关闭广告
       */
      onSelected: (position: number, value: string, enforceRemove: boolean) => {
        // this.dislikeStatus = enforceRemove;
        ATAdapterUtil.logWarn(that.TAG,
          "dislike......onSelected:position=" + position + ",value:" + value + ",enforce=" +
            enforceRemove);
        that.adEventListener?.onAdClose()
      },

      /**
       * 点击取消
       */
      onCancel: () => {
        ATAdapterUtil.logWarn(that.TAG, "dislike......onCancel");
      }
    });
    this.nativeAd.setVideoAdListener({
      onVideoLoad: () => {
        ATAdapterUtil.logWarn(that.TAG, "onVideoLoad......");
      },
      /**
       * 视频广告加载失败（原生MediaPlayer内部提供的错误类型）
       * @param errorCode 错误类型：
       *
       */
      onVideoError: (errorCode: number, errorMsg: string) => {
        ATAdapterUtil.logWarn(that.TAG,
          "onVideoError......errorCode=" + errorCode + ",errorMsg=" + errorMsg);
        that.adEventListener?.onAdVideoPlayFailed(errorCode, errorMsg);
      },

      /**
       * 视频广告播放回调
       *
       * @param ad
       */
      onVideoAdStartPlay: () => {
        ATAdapterUtil.logWarn(that.TAG, "onVideoAdStartPlay......");
        that.adEventListener?.onAdVideoPlayStart();
      },

      /**
       * 视频广告暂停回调
       *
       * @param ad
       */
      onVideoAdPaused: () => {
        ATAdapterUtil.logWarn(that.TAG, "onVideoAdPaused......");
      },

      /**
       * 视频广告续播
       *
       * @param ad
       */
      onVideoAdContinuePlay: () => {
        ATAdapterUtil.logWarn(that.TAG, "onVideoAdContinuePlay......");
      },

      /**
       * 视频播放进度
       *
       * @param current
       * @param duration
       */
      onProgressUpdate: (current: number, duration: number) => {
        // ATAdapterUtil.logWarn(that.TAG,"onProgressUpdate......current=" + current + ",duration=" + duration);
      },

      /**
       * 视频广告播放完成回调
       *
       * @param ad
       */
      onVideoAdComplete: () => {
        ATAdapterUtil.logWarn(that.TAG, "onVideoAdComplete......");
        that.adEventListener?.onAdVideoPlayEnd();
      },
    });
  }

  getCloseClickHandler(): (context: object, event: ClickEvent) => void {
    return (context: object, event: ClickEvent) => {
      this.nativeAd.getDislikeDialog()?.showDislikeDialog(context);
    }
  }

  prepare(adContainerId: string, uiContext: UIContext, prepareInfo: ATNativePrepareInfo): void {
    const clickViewIds = new CSJArrayList<string>();
    const creativeViewIds = new CSJArrayList<string>();
    for (let clickId of prepareInfo.clickViewIds) {
      clickViewIds.addAdId(clickId);
    }
    for (let clickId of prepareInfo.creativeViewIds) {
      creativeViewIds.addAdId(clickId);
    }
    this.nativeAd.registerViewForInteraction(adContainerId, uiContext, clickViewIds, creativeViewIds);
  }
}


@Builder
export function buildVideoView(adObj: Object) {
  NodeContainer((adObj as CSJFeedAd).getAdComponent());
}

class ATTTAppInfo extends ATAdAppInfo {
  private ad: CSJFeedAd;

  constructor(ad: CSJFeedAd) {
    super();
    this.ad = ad;
  }

  getPublisher(): string {
    return this.ad.getComplianceInfo()?.getDeveloperName() ?? "";
  }

  getAppVersion(): string {
    return this.ad.getComplianceInfo()?.getAppVersion() ?? "";
  }

  getAppPrivacyUrl(): string {
    return this.ad.getComplianceInfo()?.getPrivacyUrl() ?? "";
  }

  getAppPermissionInfo(): string {
    // return this.ad.getComplianceInfo()?.get
    return "";
  }

  getAppSize(): number {
    return this.ad.getAppScore();
  }

  getAppScore(): number {
    return this.ad.getAppScore();
  }

  getAppPermissionUrl(): string {
    return this.ad.getComplianceInfo()?.getPermissionUrl() ?? "";
  }

  getFunctionUrl(): string {
    return this.ad.getComplianceInfo()?.getFunctionDescUrl() ?? "";
  }
}
