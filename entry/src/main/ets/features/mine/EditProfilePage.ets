import { photoAccessHelper } from '@kit.MediaLibraryKit';
import {
  M3Card,
  M3CardVariant,
  M3EmptyState,
  M3FilledButton,
  M3FilterChip,
  M3TonalButton,
  M3TopAppBar
} from '../../core/components/M3Components';
import { UserInfo } from '../../core/network/ApiModels';
import { TokenManager } from '../../core/network/TokenManager';
import {
  AppStorageKeys,
  M3ColorScheme,
  M3Shapes,
  ThemeManager
} from '../../core/theme/M3Theme';
import { MineRepository } from './MineRepository';

const GENDER_OPTIONS: string[] = ['男', '女', '保密'];

/**
 * 编辑个人资料页面（对接 PUT /magipoke/person/info 与头像上传）
 */
@Component
export struct EditProfilePage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.AUTH_LOGGED_IN) isLoggedIn: boolean = false;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;

  @State avatarUrl: string = '';
  @State nickname: string = '';
  @State introduction: string = '';
  @State gender: string = '保密';
  @State birthday: string = '';
  @State qq: string = '';
  @State phone: string = '';

  @State isUploadingAvatar: boolean = false;
  @State isSaving: boolean = false;

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (_err) {
      // 忽略提示框异常
    }
  }

  aboutToAppear(): void {
    const info: UserInfo | null = TokenManager.getInstance().getUserInfo();
    if (info !== null) {
      this.avatarUrl = info.photo_src !== undefined ? info.photo_src : '';
      this.nickname = info.nickname !== undefined ? info.nickname : '';
      this.introduction = info.introduction !== undefined ? info.introduction : '';
      this.gender = info.gender !== undefined && info.gender.length > 0 ? info.gender : '保密';
      this.birthday = info.birthday !== undefined ? info.birthday : '';
      this.qq = info.qq !== undefined ? info.qq : '';
      this.phone = info.phone !== undefined ? info.phone : '';
    }
  }

  private async handlePickAndUploadAvatar(): Promise<void> {
    if (this.isUploadingAvatar) {
      return;
    }
    try {
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
      if (result.photoUris.length === 0) {
        return;
      }
      this.isUploadingAvatar = true;
      const newUrl: string = await MineRepository.getInstance().uploadAvatarFromUri(result.photoUris[0]);
      if (newUrl.length > 0) {
        this.avatarUrl = newUrl;
      } else {
        const latest: UserInfo | null = TokenManager.getInstance().getUserInfo();
        if (latest !== null && latest.photo_src !== undefined) {
          this.avatarUrl = latest.photo_src;
        }
      }
      this.showToast('头像已更新');
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '头像上传失败';
      this.showToast(msg);
    } finally {
      this.isUploadingAvatar = false;
    }
  }

  private async handleSave(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    this.isSaving = true;
    try {
      await MineRepository.getInstance().updatePersonInfo({
        nickname: this.nickname,
        introduction: this.introduction,
        phone: this.phone,
        qq: this.qq,
        gender: this.gender,
        birthday: this.birthday
      });
      this.showToast('资料已保存');
      this.pageStack.pop();
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '保存失败';
      this.showToast(msg);
    } finally {
      this.isSaving = false;
    }
  }

  @Builder
  private FormInputRow(
    label: string,
    placeholder: string,
    value: string,
    inputType: InputType,
    onValueChange: (val: string) => void
  ): void {
    Column({ space: 6 }) {
      Text(label)
        .fontSize(12.5)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.colors().onSurfaceVariant)
        .width('100%')
      TextInput({ placeholder: placeholder, text: value })
        .width('100%')
        .height(44)
        .type(inputType)
        .borderRadius(M3Shapes.medium)
        .backgroundColor(this.colors().surfaceContainerHigh)
        .fontColor(this.colors().onSurface)
        .placeholderColor(this.colors().outline)
        .padding({ left: 14, right: 14 })
        .onChange(onValueChange)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: '编辑资料',
          showBack: true,
          onBack: () => {
            this.pageStack.pop();
          }
        })

        if (!this.isLoggedIn) {
          Column() {
            M3EmptyState({
              iconText: '○',
              title: '未登录',
              description: '登录红岩统一账号后才能修改个人资料。'
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else {
          Scroll() {
            Column({ space: 14 }) {
              // 头像卡片
              M3Card({ variant: M3CardVariant.FILLED }) {
                Row({ space: 14 }) {
                  Image(
                    this.avatarUrl.length > 0
                      ? this.avatarUrl
                      : $r('app.media.default_avatar')
                  )
                    .alt($r('app.media.default_avatar'))
                    .width(64)
                    .height(64)
                    .borderRadius(M3Shapes.full)
                    .objectFit(ImageFit.Cover)

                  Column({ space: 4 }) {
                    Text('个人头像')
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors().onSurface)
                    Text('支持 JPG / PNG，不超过 10 MB')
                      .fontSize(12)
                      .fontColor(this.colors().onSurfaceVariant)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  M3TonalButton({
                    label: this.isUploadingAvatar ? '正在加载' : '更换头像',
                    isEnabled: !this.isUploadingAvatar,
                    onPressed: () => {
                      this.handlePickAndUploadAvatar();
                    }
                  })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }

              // 资料表单卡片
              M3Card({ variant: M3CardVariant.ELEVATED }) {
                Column({ space: 14 }) {
                  this.FormInputRow(
                    '昵称',
                    '请输入昵称',
                    this.nickname,
                    InputType.Normal,
                    (val: string) => {
                      this.nickname = val;
                    }
                  )

                  this.FormInputRow(
                    '个性签名',
                    '一句话介绍自己',
                    this.introduction,
                    InputType.Normal,
                    (val: string) => {
                      this.introduction = val;
                    }
                  )

                  Column({ space: 6 }) {
                    Text('性别')
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors().onSurfaceVariant)
                      .width('100%')
                    Row({ space: 8 }) {
                      ForEach(GENDER_OPTIONS, (opt: string) => {
                        M3FilterChip({
                          label: opt,
                          selected: this.gender === opt,
                          onToggle: () => {
                            this.gender = opt;
                          }
                        })
                      }, (opt: string) => `gender_${opt}`)
                    }
                    .width('100%')
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)

                  this.FormInputRow(
                    '生日',
                    'YYYY-MM-DD',
                    this.birthday,
                    InputType.Normal,
                    (val: string) => {
                      this.birthday = val;
                    }
                  )

                  this.FormInputRow(
                    'QQ',
                    '请输入 QQ 号',
                    this.qq,
                    InputType.Number,
                    (val: string) => {
                      this.qq = val;
                    }
                  )

                  this.FormInputRow(
                    '手机号',
                    '请输入手机号',
                    this.phone,
                    InputType.PhoneNumber,
                    (val: string) => {
                      this.phone = val;
                    }
                  )
                }
                .width('100%')
              }

              M3FilledButton({
                label: this.isSaving ? '正在加载' : '保存修改',
                isLoading: this.isSaving,
                onPressed: () => {
                  this.handleSave();
                }
              })
                .margin({ top: 4 })

              Blank().height(this.navBarHeight + 16)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 8, bottom: 24 })
          }
          .width('100%')
          .align(Alignment.TopStart)
          .layoutWeight(1)
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
    }
    .hideTitleBar(true)
  }
}
