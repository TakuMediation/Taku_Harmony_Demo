import { CSJNativeExpressAd } from "@csj/openadsdk";
import { ATAdapterUtil, ATBannerAdShowConfig, CustomBannerAd } from "anythink_sdk";

export class ATTTBannerAd extends CustomBannerAd {
  private readonly TAG: string = 'ATTTBannerAd';
  private expressAd: CSJNativeExpressAd;
  private onRenderFail?: (code: number, msg: string) => void;
  private onRenderSuccess?: (width: number, height: number) => void;

  constructor(expressAd: CSJNativeExpressAd) {
    super();
    this.expressAd = expressAd;
    this.initAdListener();
  }

  getAdObj(): Nullable<Object> {
    return this.expressAd;
  }

  getAdShowFunc(): (adObj: Object, showConfig?: ATBannerAdShowConfig) => void {
    return buildAdView;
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
function buildAdView(adObj: Object, showConfig?: ATBannerAdShowConfig) {
  NodeContainer((adObj as CSJNativeExpressAd).getAdComponent())
}