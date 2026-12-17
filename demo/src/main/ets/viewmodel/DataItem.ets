/**
 * Description:
 * Created by Quin on 2024/9/24
 **/
import { NativeAd } from 'anythink_sdk';
import { util } from '@kit.ArkTS';

export class DataItem {
  /**
   * native ad object
   */
  nativeAd?: NativeAd;

  /**
   * 列表项唯一标识，作为ForEach的键值
   */
  id: string = util.generateRandomUUID();

  /**
   * 非广告信息流item的标题
   */
  title: string = "";

  /**
   * 非广告信息流item的正文
   */
  desc: string = "";
}