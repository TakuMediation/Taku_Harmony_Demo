import { CSJFeedAd, CSJNativeAd } from "@csj/openadsdk";
import { ATAdapterUtil, ATNativeAdType, CustomNativeAd } from "anythink_sdk";

export class ATTTNativeExpressAd extends CustomNativeAd {
  private readonly TAG: string = "ATTTNativeExpressAd";
  private nativeAd: CSJFeedAd;

  constructor(nativeAd: CSJFeedAd) {
    super();
    this.nativeAd = nativeAd;
    this.initAdListener();
  }

  getNativeAdType(): ATNativeAdType {
    return ATNativeAdType.EXPRESS;
  }

  getAdObj(): Nullable<Object> {
    return this.nativeAd;
  }

  destroy(): void {
    this.nativeAd.destroy()
  }

  getAdShowFunc(): (adObj: Object) => void {
    return buildAdView;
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
        that.adEventListener?.onAdClick();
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
        that.adEventListener?.onAdClose();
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
}

@Builder
function buildAdView(adObj: Object) {
  NodeContainer((adObj as CSJFeedAd).getAdComponent());
}