import { CSJFeedAd, CSJFullAd, CSJNativeExpressAd, CSJRewardAd, CSJSplashAd } from "@csj/openadsdk";
import {
  ATAdapterUtil,
  ATBiddingNotice,
  ATBiddingNoticeData,
  ATBiddingType,
  ATNotifyListener,
  AT_CURRENCY
} from "anythink_sdk";

export class ATTTBiddingNotice implements ATBiddingNotice {
  private readonly TAG = "ATTTBiddingNotice";
  csjFeedAd?: CSJFeedAd;
  csjNativeExpressAd?: CSJNativeExpressAd;
  csjInterAd?: CSJFullAd;
  csjRewardAd?: CSJRewardAd;
  csjSplashAd?: CSJSplashAd;

  notifyBidWin(noticeData: ATBiddingNoticeData, listener?: ATNotifyListener | undefined): void {
    const secondPrice = noticeData.secondPrice;
    ATAdapterUtil.logWarn(this.TAG, `notifyBidWin() >>> secondPrice: ${secondPrice}`);
    if (this.csjFeedAd) {
      this.csjFeedAd.win(secondPrice);
    }
    if (this.csjNativeExpressAd) {
      this.csjNativeExpressAd.win(secondPrice);
    }
    if (this.csjRewardAd) {
      this.csjRewardAd.win(secondPrice);
    }
    if (this.csjInterAd) {
      this.csjInterAd.win(secondPrice);
    }
    if (this.csjSplashAd) {
      this.csjSplashAd.win(secondPrice);
    }
    listener?.onResult(true); // since v6.0.19 告知AdWinLossMgr处理上报信息
  }

  notifyBidLoss(noticeData: ATBiddingNoticeData, listener?: ATNotifyListener | undefined): void {
    let lossReason = "201";
    switch (noticeData.lossCode) {
      case ATBiddingType.BID_TIMEOUT:
        lossReason = "2";
        break;
      case ATBiddingType.BID_FAILED_FLOOR:
      case ATBiddingType.BID_FAILED_WF:
      case ATBiddingType.BID_FAILED_HB:
        lossReason = "102"
        break;
      case ATBiddingType.BID_EXPIRED:
        lossReason = "201";
        break;
    }
    const winPrice = noticeData.winPrice;
    ATAdapterUtil.logWarn(this.TAG, `notifyBidLoss() >>> winPrice: ${winPrice}, lossReason: ${lossReason}`);
    if (this.csjFeedAd) {
      this.csjFeedAd.loss(winPrice, lossReason);
    }
    if (this.csjNativeExpressAd) {
      this.csjNativeExpressAd.loss(winPrice, lossReason);
    }
    if (this.csjRewardAd) {
      this.csjRewardAd.loss(winPrice, lossReason);
    }
    if (this.csjInterAd) {
      this.csjInterAd.loss(winPrice, lossReason);
    }
    if (this.csjSplashAd) {
      this.csjSplashAd.loss(winPrice, lossReason);
    }
    listener?.onResult(true); // since v6.0.19 告知AdWinLossMgr处理上报信息
  }

  notifyBidDisplay(noticeData: ATBiddingNoticeData, listener?: ATNotifyListener | undefined): void {
    const displayPrice = noticeData.displayPrice;
    ATAdapterUtil.logWarn(this.TAG, `notifyBidDisplay() >>> displayPrice: ${displayPrice}`);
    if (this.csjFeedAd) {
      this.csjFeedAd.setPrice(displayPrice);
    }
    if (this.csjNativeExpressAd) {
      this.csjNativeExpressAd.setPrice(displayPrice);
    }
    if (this.csjRewardAd) {
      this.csjRewardAd.setPrice(displayPrice);
    }
    if (this.csjInterAd) {
      this.csjInterAd.setPrice(displayPrice);
    }
    if (this.csjSplashAd) {
      this.csjSplashAd.setPrice(displayPrice);
    }
  }

  getPriceCurrency(): AT_CURRENCY {
    return AT_CURRENCY.RMB_CENT;
  }
}