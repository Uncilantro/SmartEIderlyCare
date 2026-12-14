import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { IStorage } from './IStorage';

/**
 * 基于 Preferences 的本地存储实现。
 * 实现 IStorage 抽象,是依赖倒置中的"具体层"。
 * 单一职责:只负责持久化读写,不含业务逻辑。
 */
export class StorageService implements IStorage {
  private static store: preferences.Preferences | undefined;
  private static instance: StorageService | undefined;

  static getInstance(): StorageService {
    if (StorageService.instance === undefined) {
      StorageService.instance = new StorageService();
    }
    return StorageService.instance;
  }

  async init(context: common.UIAbilityContext): Promise<void> {
    if (StorageService.store !== undefined) {
      return;
    }
    StorageService.store = await preferences.getPreferences(context, 'smart_elderly_care');
  }

  async read(key: string, defaultValue: string): Promise<string> {
    if (StorageService.store === undefined) {
      return defaultValue;
    }
    const value = await StorageService.store.get(key, defaultValue);
    return value as string;
  }

  async write(key: string, value: string): Promise<void> {
    if (StorageService.store === undefined) {
      return;
    }
    await StorageService.store.put(key, value);
    await StorageService.store.flush();
  }
}
