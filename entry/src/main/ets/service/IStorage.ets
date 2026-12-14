/**
 * 存储抽象接口 —— 依赖倒置原则(DIP)的关键。
 * 业务仓储层只依赖此抽象,不依赖 Preferences / 数据库等具体实现。
 * 更换存储实现(如改为云端、关系库)时,上层代码无需改动。
 */
export interface IStorage {
  read(key: string, defaultValue: string): Promise<string>;
  write(key: string, value: string): Promise<void>;
}
