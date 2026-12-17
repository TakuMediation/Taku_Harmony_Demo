import { ATAdError, ATAdInfo, ATNativeAd, BuildATNativeAdExpressView, formatAdError } from 'anythink_sdk'
import { TitleComponent } from '../../view/TitleComponent';
import { DataItem } from '../../viewmodel/DataItem';
import { DataItemDataSource } from '../../viewmodel/DataItemDataSource';
import { NativeAdItemComponent } from '../../view/NativeAdItemComponent';
import { logMsg } from '../../utils/PrinLogUtil';
import { router } from '@kit.ArkUI';
import { IsAdReadyButton } from '../FullscreenAdPage';
import { ToastUtil } from '../../utils/ToastUtil';
import { DemoConstants } from '../../entryability/DemoConstants';

/**
 * 非广告的信息流item：宽度占满父容器、高度36，内容为标题+icon+正文+大图（系统内置图片资源）
 */
@Builder
function FeedItemView(item: DataItem) {
  Row() {
    // icon
    Image($r('sys.media.ohos_ic_public_clock'))
      .width(36)
      .height(36)
      .margin({ right: 8 })
    Column() {
      // 标题
      Text(item.title)
        .fontSize(14)
        .fontColor("#000000")
        .maxLines(1)
        .textAlign(TextAlign.Start)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      // 正文
      Text(item.desc)
        .fontSize(11)
        .fontColor("#666666")
        .maxLines(1)
        .textAlign(TextAlign.Start)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
    // 大图
    Image($r('sys.media.ohos_ic_public_camera'))
      .width(144)
      .height(144)
      .objectFit(ImageFit.Cover)
      .margin({ left: 8 })
  }
  .width('100%')
  .height(144)
  .padding({ left: 15, right: 15 })
}

/**
 * Description:自渲染测试页面
 * Created by Quin on 2024/9/24
 **/
@Entry
@Component
struct NativeAdPage {
  // readonly NATIVE_PLACE_ID = "b66f534154c669";
  // readonly NATIVE_EXPRESS_PLACE_ID = "b66f530199d839";

  private readonly tag = 'NativeAdPage';
  private placementId: string = '';
  private atNativeAd?: ATNativeAd;
  private dataSource: DataItemDataSource = new DataItemDataSource();
  @State nativeAdType: string = "";
  @State adMsg: string = "";
  private feedItemCount: number = 0;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    let record = router.getParams() as Record<string, string>;
    this.placementId = record['placementId'];
  }

  build() {
    Column() {
      TitleComponent({ title: "测试原生广告" })
      Row() {
        Button("Load Ad")
          .height(36)// .width('624px')
          .margin({ top: '2%' })
          .type(ButtonType.Capsule)
          .onClick(() => {
            this.requestAd();
          })
        IsAdReadyButton({
          isAdReadyFunc: () => {
            const isAdReady = this.atNativeAd?.isAdReady();
            this.printLog("ad ready status: " + isAdReady)
          }
        }).height(36)
          .margin({ top: '2%', left: '2%' })
      }

      Row() {
        Button("Show Ad")
          .height(36)// .width('624px')
          .margin({ top: '2%' })
          .type(ButtonType.Capsule)
          .onClick(() => {
            this.showAd();
          })
        Button("Remove Ad")
          .height(36)// .width('624px')
          .margin({ top: '2%', left: '2%' })
          .type(ButtonType.Capsule)
          .onClick(() => {
            this.removeLastAdItem();
          })
      }

      Row() {
        Button("Add Item")
          .height(36)// .width('624px')
          .margin({ top: '2%' })
          .type(ButtonType.Capsule)
          .onClick(() => {
            this.addFeedItem();
          })
        Button("Remove Item")
          .height(36)// .width('624px')
          .margin({ top: '2%', left: '2%' })
          .type(ButtonType.Capsule)
          .onClick(() => {
            this.removeLastFeedItem();
          })
      }

      Text(`渲染方式：${this.nativeAdType}`)
        .fontSize("18fp")
        .fontColor($r('sys.color.black'))
        .textAlign(TextAlign.Start)
        .margin({ left: 20, top: 20 })
      Text(`日志打印：${this.adMsg}`)
        .fontSize("15fp")// .fontColor($r('sys.color.gray_01'))
        .textAlign(TextAlign.Start)
        .margin({ left: 20, top: 20 })
      Divider()
        .margin({ top: 20, bottom: 20 })
      List({ scroller: this.scroller }) {
        LazyForEach(this.dataSource, (item: DataItem) => {
          ListItem() {
            if (item.nativeAd) {
              Column() {
                if (item.nativeAd?.isNativeExpress()) {
                  //模板渲染
                  BuildATNativeAdExpressView(item.nativeAd);
                } else {
                  //自渲染
                  NativeAdItemComponent({ itemInfo: item })
                }
              }.width('100%')
            } else {
              //非广告的信息流item
              FeedItemView(item)
            }
          }
        }, (item: DataItem) => item.id)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
    }
    .height("100%")
  }

  private requestAd() {
    const atNativeAd = new ATNativeAd(this.placementId);
    this.atNativeAd = atNativeAd;
    atNativeAd.setAdListener({
      onAdLoaded: (): void => {
        this.printLog("onAdLoaded() >>> ");
        // this.showAd();
      },
      onAdLoadFailed: (adError: ATAdError): void => {
        this.printLog("onAdLoadFailed() >>> ", undefined, adError);
      },
      onAdOtherStatus: (adInfo?: ATAdInfo | undefined): void => {
        this.printLog("onAdOtherStatus() >>> ", adInfo);
      }
    });
    atNativeAd.loadAd({
      context: getContext(),
      uiContext: this.getUIContext(),
      windowStage: DemoConstants.windowStage // set windowStage since 6.0.19
    });
  }

  private showAd() {
    if (!this.atNativeAd) {
      this.printLog("ad is not ready.")
      return;
    }
    const nativeAd = this.atNativeAd.getNativeAd();
    if (!nativeAd) {
      this.printLog("ad is not ready.")
      return;
    }
    const dataItem = new DataItem();
    dataItem.nativeAd = nativeAd;
    nativeAd?.setNativeAdEventListener({
      onAdShow: (adInfo: ATAdInfo): void => {
        this.printLog("onAdShow() >>> ", adInfo);
      },
      onAdClose: (adInfo: ATAdInfo): void => {
        this.printLog("onAdClose() >>> ", adInfo);
        this.removeAdItem(dataItem);
      },
      onAdClick: (adInfo: ATAdInfo): void => {
        this.printLog("onAdClick() >>> ", adInfo);
      },
      onAdVideoResume: (adInfo: ATAdInfo): void => {
        this.printLog("onAdVideoResume() >>> ", adInfo);
      },
      onAdVideoPause: (adInfo: ATAdInfo): void => {
        this.printLog("onAdVideoPause() >>> ", adInfo);
      },
      onAdVideoPlayStart: (adInfo: ATAdInfo): void => {
        this.printLog("onAdVideoPlayStart() >>> ", adInfo);
      },
      onAdVideoPlayEnd: (adInfo: ATAdInfo): void => {
        this.printLog("onAdVideoPlayEnd() >>> ", adInfo);
      },
      onAdVideoPlayFailed: (adError: ATAdError, adInfo?: ATAdInfo | undefined): void => {
        this.printLog("onAdVideoPlayFailed() >>> ", adInfo, adError);
      }
    })

    if (nativeAd?.isNativeExpress()) {
      this.nativeAdType = "模板";
    } else {
      this.nativeAdType = "自渲染";
    }
    this.dataSource.push(dataItem);
    this.scrollToBottom();
  }

  /**
   * 在列表末尾插入一条非广告的信息流item
   */
  private addFeedItem() {
    this.feedItemCount++;
    const item = new DataItem();
    item.title = `信息流标题 #${this.feedItemCount}`;
    item.desc = `第${this.feedItemCount}条非广告信息流内容`;
    this.dataSource.push(item);
    this.scrollToBottom();
  }

  /**
   * 删除列表从后往前的第一条非广告信息流item
   */
  private removeLastFeedItem() {
    for (let i = this.dataSource.totalCount() - 1; i >= 0; i--) {
      if (!this.dataSource.getData(i).nativeAd) {
        const title = this.dataSource.getData(i).title;
        this.dataSource.removeAt(i);
        this.printLog(`remove feed item: ${title}`);
        return;
      }
    }
    this.printLog("no feed item to remove.");
  }

  /**
   * 删除列表末尾的第一条广告item（从后往前找）
   */
  private removeLastAdItem() {
    for (let i = this.dataSource.totalCount() - 1; i >= 0; i--) {
      if (this.dataSource.getData(i).nativeAd) {
        this.dataSource.removeAt(i);
        this.printLog("remove ad item.");
        return;
      }
    }
    this.printLog("no ad item to remove.");
  }

  private removeAdItem(target: DataItem) {
    const index = this.dataSource.indexOf(target);
    if (index >= 0) {
      this.dataSource.removeAt(index);
    }
  }

  private scrollToBottom() {
    if (this.dataSource.totalCount() > 0) {
      this.scroller.scrollToIndex(this.dataSource.totalCount() - 1);
    }
  }

  private printLog(msg: string, adInfo?: ATAdInfo, adError?: ATAdError) {
    let adMsg = '';
    if (adError) {
      adMsg = `${msg}${formatAdError(adError)}`;
    } else {
      adMsg = msg;
    }
    this.adMsg = adMsg;
    ToastUtil.show(adMsg);
    logMsg(adMsg, adInfo, adError);
  }
}

