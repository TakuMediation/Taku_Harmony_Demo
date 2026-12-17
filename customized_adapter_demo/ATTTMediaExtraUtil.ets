/** CSJ setMediaExtra 仅支持单层 JSON 对象（值须为标量，不可嵌套 object/array） */

import hilog from '@ohos.hilog';

export function pickFlatJsonMediaExtra(...candidates: string[]): string | undefined {
  for (const raw of candidates) {
    const extra = toFlatJsonMediaExtra(raw);
    if (extra) {
      return extra;
    }
  }
  return undefined;
}

export function toFlatJsonMediaExtra(raw: string): string | undefined {
  const text = raw?.trim();
  // 空字符串不参与 setMediaExtra
  if (!text) {
    return undefined;
  }
  try {
    const data = JSON.parse(text) as Record<string, Object>;
    // 根节点必须是对象，数组/null 等类型 CSJ 不接受
    if (Array.isArray(data) || typeof data !== 'object' || data === null) {
      hilog.error(0, 'anythink', `csj setMediaExtra skip, wrong obj json: ${raw}`);
      return undefined;
    }
    for (const value of Object.values(data)) {
      // 值只能是标量，嵌套 object/array 会导致 CSJ 请求异常
      if (value !== null && typeof value === 'object') {
        hilog.error(0, 'anythink', `csj setMediaExtra skip, wrong single json: ${raw}`);
        return undefined;
      }
    }
    return text;
  } catch (_) {
    hilog.error(0, 'anythink', `csj setMediaExtra skip, wrong json: ${raw}`);
    return undefined;
  }
}
