/**
 * Description: NativeAdPage列表的懒加载数据源，配合LazyForEach使用
 **/
import { DataItem } from './DataItem';

export class DataItemDataSource implements IDataSource {
  private listeners: DataChangeListener[] = [];
  private data: DataItem[] = [];

  totalCount(): number {
    return this.data.length;
  }

  getData(index: number): DataItem {
    return this.data[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const pos = this.listeners.indexOf(listener);
    if (pos >= 0) {
      this.listeners.splice(pos, 1);
    }
  }

  /**
   * 在末尾插入一条数据
   */
  push(item: DataItem): void {
    this.data.push(item);
    this.notifyDataAdd(this.data.length - 1);
  }

  /**
   * 删除指定位置的数据
   */
  removeAt(index: number): void {
    if (index >= 0 && index < this.data.length) {
      this.data.splice(index, 1);
      this.notifyDataDelete(index);
    }
  }

  indexOf(item: DataItem): number {
    return this.data.indexOf(item);
  }

  private notifyDataAdd(index: number): void {
    this.listeners.forEach((listener: DataChangeListener) => {
      listener.onDataAdd(index);
    });
  }

  private notifyDataDelete(index: number): void {
    this.listeners.forEach((listener: DataChangeListener) => {
      listener.onDataDelete(index);
    });
  }
}
