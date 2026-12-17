import { CSJConstant, CSJNativeExpressAd } from "@csj/openadsdk";
import { ATAdapterUtil, ATNativeAdType, CustomNativeAd } from "anythink_sdk";

export class ATTTExpressNativeAd extends CustomNativeAd {
  private readonly TAG: string = 'ATTTExpressNativeAd';
  private expressAd: CSJNativeExpressAd;
  private onRenderFail?: (code: number, msg: string) => void;
  private onRenderSuccess?: (width: number, height: number) => void;

  constructor(expressAd: CSJNativeExpressAd) {
    super();
    this.expressAd = expressAd;
    this.initAdListener();
  }

  getNativeAdType(): ATNativeAdType {
    return ATNativeAdType.EXPRESS;
  }

  getAdObj(): Nullable<Object> {
    return this.expressAd;
  }

  getAdShowFunc(): (adObj: Object) => void {
    return buildAdView;
  }

  destroy(): void {
    this.expressAd.destroy();
  }

  private initAdListener() {
    const that = this;
    this.expressAd.setExpressInteractionListener({
      /**
       *广告的点击回调
       * @param type 广告的交互类型
       */
      onAdClicked: (type: number) => {
        ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onAdClicked......");
        that.adEventListener?.onAdClick();
      },

      /**
       * 广告的展示回调 每个广告仅回调一次
       * @param type 广告的交互类型
       */
      onAdShow: (type: number) => {
        ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onAdShow......");
        that.adEventListener?.onAdShow();
      },

      /**
       * 模板渲染失败
       */
      onRenderFail: (code: number, msg: string) => {
        ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onRenderFail...code=" + code + ",msg=" + msg);
        if (that.onRenderFail) {
          that.onRenderFail(code, msg);
        }
      },

      /**
       * 模板渲染成功
       * @param width  返回view的宽 单位 vp
       * @param height 返回view的高 单位 vp
       */
      onRenderSuccess: (width: number, height: number) => {
        ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onRenderSuccess......width=" + width + ",height=" + height);
        //这里渲染完成,才允许回调出去
        if (that.onRenderSuccess) {
          that.onRenderSuccess(width, height);
        }
      }
    });
    const ad = this.expressAd;
    if (ad.getImageMode() == CSJConstant.IMAGE_MODE_VIDEO ||
      ad.getImageMode() == CSJConstant.IMAGE_MODE_VIDEO_VERTICAL) {
      this.expressAd.setVideoAdListener({
        onVideoLoad: () => {
          ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onVideoLoad......");
        },
        /**
         * 视频广告加载失败（原生MediaPlayer内部提供的错误类型）
         * @param errorCode 错误类型：
         *
         */
        onVideoError: (errorCode: number, errorMsg: string) => {
          ATAdapterUtil.logWarn(that.TAG,
            "FeedExpressAdPage==onVideoError......errorCode=" + errorCode + ",errorMsg=" + errorMsg);
          that.adEventListener?.onAdVideoPlayFailed(errorCode, errorMsg);
        },

        /**
         * 视频广告播放回调
         *
         * @param ad
         */
        onVideoAdStartPlay: () => {
          ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onVideoAdStartPlay......");
          that.adEventListener?.onAdVideoPlayStart();
        },

        /**
         * 视频广告暂停回调
         *
         * @param ad
         */
        onVideoAdPaused: () => {
          ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onVideoAdPaused......");
        },

        /**
         * 视频广告续播
         *
         * @param ad
         */
        onVideoAdContinuePlay: () => {
          ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onVideoAdContinuePlay......");
        },

        /**
         * 视频播放进度
         *
         * @param current
         * @param duration
         */
        onProgressUpdate: (current: number, duration: number) => {
          // ATAdapterUtil.logWarn(that.TAG,"FeedExpressAdPage==onProgressUpdate......current=" + current + ",duration=" + duration);
        },

        /**
         * 视频广告播放完成回调
         *
         * @param ad
         */
        onVideoAdComplete: () => {
          ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onVideoAdComplete......");
          that.adEventListener?.onAdVideoPlayEnd();
        },

        /**
         * 点击重播(Draw)
         */
        onClickReplay: () => {
          ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==onClickReplay......");
        }
      });
    }
    this.expressAd.setDislikeCallback({
      /**
       * dislike show
       */
      onShow: () => {
        ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==dislike......show");
      },

      /**
       * @param position 选择的位置
       * @param value 选择的内容
       * @param enforceRemove 是否强制关闭广告
       */
      onSelected: (position: number, value: string, enforceRemove: boolean) => {
        // this.dislikeStatus = enforceRemove;
        ATAdapterUtil.logWarn(that.TAG,
          "FeedExpressAdPage==dislike......onSelected:position=" + position + ",value:" + value + ",enforce=" +
            enforceRemove);
        that.adEventListener?.onAdClose()
      },

      /**
       * 点击取消
       */
      onCancel: () => {
        ATAdapterUtil.logWarn(that.TAG, "FeedExpressAdPage==dislike......onCancel");
      }
    });
  }

  setRenderListener(onRenderFail: (code: number, msg: string) => void,
    onRenderSuccess: (width: number, height: number) => void) {
    this.onRenderFail = onRenderFail;
    this.onRenderSuccess = onRenderSuccess;
  }

  startRender(uiContext: UIContext) {
    //渲染广告
    this.expressAd.render(uiContext);
  }
}

@Builder
function buildAdView(adObj: Object) {
  NodeContainer((adObj as CSJNativeExpressAd).getAdComponent());
}