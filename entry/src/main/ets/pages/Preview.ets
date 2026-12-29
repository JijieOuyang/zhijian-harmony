/**
 * 界面预览页（演示数据，不联网、不需要登录）
 *
 * 用法：在 DevEco Studio 中打开本文件 → 点击右侧「预览器（Previewer）」标签。
 * 仅用于查看界面样式；正式功能请运行 pages/Index（扫码登录后使用真实数据）。
 *
 * 视觉：中性浅灰白背景 + HarmonyOS 26（API 26）「沉浸光感」系统材质
 *       （uiMaterial.ImmersiveMaterial：ULTRA_THIN / REGULAR / ULTRA_THICK + 白色提亮 + 阴影）
 *       + 悬浮顶栏 / 悬浮底栏 + 卡片厚模糊玻璃；低版本回退为白底 + BlurStyle.COMPONENT_THICK。
 * 动效：页面切换（登录/主界面/详情/发动态）转场、Tab 切换淡入上滑、Tab 指示条过渡。
 */
import { AccentPicker, paletteFor } from './Brand';
import { uiMaterial } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { resourceManager } from '@kit.LocalizationKit';

@Entry
@Component
struct PreviewPage {
  @State demoTab: number = 0;
  @State detailOpen: boolean = false;
  @State composeOpen: boolean = false;
  // 点赞状态（预览页可直接点卡片上的心形图标，点完变红）
  @State feed1Liked: boolean = false;
  @State feed1Likes: number = 128;
  @State feed2Liked: boolean = false;
  @State feed2Likes: number = 56;
  @State me1Liked: boolean = false;
  @State me1Likes: number = 12;
  @State me2Liked: boolean = false;
  @State me2Likes: number = 28;
  // 详情页演示评论的点赞状态
  @State demoComment1Liked: boolean = false;
  @State demoComment1Likes: number = 3;
  @State demoComment2Liked: boolean = false;
  @State demoComment2Likes: number = 1;

  // 图片放大预览
  @State previewOpen: boolean = false;
  @State previewSrc: ResourceStr = '';
  @State previewKey: string = '';
  @State backdropAlpha: number = 0;
  @State previewScale: number = 1;
  @State previewTx: number = 0;
  @State previewTy: number = 0;
  @State viewerX: number = 0;
  @State viewerY: number = 0;
  private previewClosing: boolean = false;
  private pageWidth: number = 360;
  private pageHeight: number = 800;
  private pageOriginX: number = 0;
  private pageOriginY: number = 0;
  private thumbRects: Map<string, number[]> = new Map();
  private previewScaleStart: number = 1;
  private previewTxStart: number = 0;
  private previewTyStart: number = 0;

  // 发动态（演示）：只做交互演示，不会真正发送
  @State composeText: string = '';
  @State composeTopicId: string = '';
  @State composeSending: boolean = false;

  // 沉浸光感/系统材质（API 26+ 且设备支持时生效；否则回退为白底/深色底 + 模糊玻璃）
  @State hasGlass: boolean = false;
  private glassBar: uiMaterial.ImmersiveMaterial | undefined = undefined;

  // 设置（预览页用本地状态演示交互；正式 App 在 EntryAbility 里持久化）
  @State themeMode: string = 'system'; // system / light / dark
  @State accentStyle: string = 'forest';
  @State glassLevel: number = 2;       // 0 清透 / 1 标准 / 2 浓厚
  @State animEnabled: boolean = true;
  @State systemDark: boolean = false;
  @State settingsOpen: boolean = false;

  aboutToAppear(): void {
    this.detectSystemTheme();
    this.initGlass();
  }

  private detectSystemTheme(): void {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.systemDark = ctx.resourceManager.getConfigurationSync().colorMode === resourceManager.ColorMode.DARK;
    } catch (err) {
      this.systemDark = false;
    }
  }

  private darkNow(): boolean {
    if (this.themeMode === 'dark') {
      return true;
    }
    if (this.themeMode === 'light') {
      return false;
    }
    return this.systemDark;
  }

  private tc(light: string): string {
    if (!this.darkNow()) {
      return light === '#111111' && !this.isYellow() ? '#172D28' : light;
    }
    if (light === '#111111') { return '#FFFFFF'; }
    if (light === '#333333') { return '#F2F2F7'; }
    if (light === '#555555') { return '#E5E5EA'; }
    if (light === '#666666') { return '#D1D1D6'; }
    if (light === '#888888') { return '#C7C7CC'; }
    if (light === '#999999') { return '#AEAEB2'; }
    if (light === '#AAAAAA') { return '#98989F'; }
    if (light === '#0A59F7') { return '#6EA8FF'; }
    if (light === '#D93025') { return '#FF6B60'; }
    if (light === '#E5484D') { return '#FF6B6B'; }
    return light;
  }

  private pc(light: string, dark: string): string {
    return this.darkNow() ? dark : light;
  }

  private isYellow(): boolean {
    return this.accentStyle === 'yellow';
  }

  private pageBg(): string {
    return this.isYellow() ? this.pc('#FFFFFF', '#000000') : this.pc('#F7F8F4', '#101B18');
  }

  private accentBg(): string {
    const palette = paletteFor(this.accentStyle);
    return this.darkNow() ? palette.dark : palette.light;
  }

  private onAccent(): string {
    if (this.isYellow()) { return this.pc('#111111', '#FFFFFF'); }
    return this.darkNow() ? '#142320' : '#FFFFFF';
  }

  private accentInk(): string {
    return this.isYellow() ? this.pc('#8A6D00', '#E5C543') : this.accentBg();
  }

  private accentShadow(): string {
    return this.isYellow() ? '#40FFD60A' : '#35' + this.accentBg().slice(1);
  }
  private cardBg(): string {
    const d: boolean = this.darkNow();
    if (this.glassLevel === 0) { return d ? '#591C1C1E' : '#59FFFFFF'; }
    if (this.glassLevel === 2) { return d ? '#991C1C1E' : '#99FFFFFF'; }
    return d ? '#731C1C1E' : '#73FFFFFF';
  }

  private cardBlur(): BlurStyle {
    if (this.glassLevel === 0) { return BlurStyle.COMPONENT_THICK; }
    return BlurStyle.COMPONENT_ULTRA_THICK;
  }

  private cardBorder(): string {
    if (this.darkNow()) {
      return this.glassLevel === 2 ? '#66FFFFFF' : (this.glassLevel === 0 ? '#2EFFFFFF' : '#47FFFFFF');
    }
    return '#FFFFFFFF';
  }

  private cardShadow(): string {
    return this.darkNow() ? '#66000000' : '#26101828';
  }

  private barBg(): string {
    const d: boolean = this.darkNow();
    if (this.glassLevel === 0) { return d ? '#331C1C1E' : '#33F4F6FA'; }
    if (this.glassLevel === 2) { return d ? '#661C1C1E' : '#66EEF1F6'; }
    return d ? '#4D1C1C1E' : '#4DF1F3F8';
  }

  private barBorder(): string {
    return this.darkNow() ? '#59FFFFFF' : '#F2FFFFFF';
  }

  private panelBg(): string {
    const d: boolean = this.darkNow();
    if (this.glassLevel === 0) { return d ? '#4D1C1C1E' : '#4DF6F7FA'; }
    if (this.glassLevel === 2) { return d ? '#8C1C1C1E' : '#8CF0F2F7'; }
    return d ? '#661C1C1E' : '#66F3F5F9';
  }
  private applyTheme(mode: string): void {
    this.themeMode = mode;
    this.initGlass();
  }

  private applyAccent(style: string): void {
    if (this.accentStyle === style) { return; }
    this.accentStyle = style;
  }

  private applyGlass(level: number): void {
    this.glassLevel = level;
    this.initGlass();
  }

  private resetSettings(): void {
    this.themeMode = 'system';
    this.accentStyle = 'forest';
    this.glassLevel = 2;
    this.animEnabled = true;
    this.initGlass();
    this.toast('已恢复默认设置（演示）');
  }

  private scaleTransition(from: number): TransitionEffect {
    if (!this.animEnabled) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.OPACITY
      .combine(TransitionEffect.scale({ x: from, y: from }))
      .animation({ duration: 240, curve: Curve.FastOutSlowIn });
  }

  private slideXTransition(): TransitionEffect {
    if (!this.animEnabled) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.translate({ x: '100%' })
      .combine(TransitionEffect.OPACITY)
      .animation({ duration: 240, curve: Curve.FastOutSlowIn });
  }

  private slideYTransition(): TransitionEffect {
    if (!this.animEnabled) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.translate({ y: '100%' })
      .combine(TransitionEffect.OPACITY)
      .animation({ duration: 240, curve: Curve.FastOutSlowIn });
  }

  private tabTransition(): TransitionEffect {
    if (!this.animEnabled) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 8 })),
      TransitionEffect.OPACITY
    ).animation({ duration: 180, curve: Curve.FastOutSlowIn });
  }

  private initGlass(): void {
    if (deviceInfo.sdkApiVersion >= 26 && uiMaterial.isImmersiveMaterialSupported()) {
      this.hasGlass = true;
      const d: boolean = this.darkNow();
      const barStyle: uiMaterial.ImmersiveStyle = this.glassLevel === 0
        ? uiMaterial.ImmersiveStyle.ULTRA_THIN
        : (this.glassLevel === 2 ? uiMaterial.ImmersiveStyle.ULTRA_THICK : uiMaterial.ImmersiveStyle.REGULAR);
      let barTint: string = '#66FFFFFF';
      if (d) {
        barTint = this.glassLevel === 0 ? '#26000000' : (this.glassLevel === 2 ? '#66000000' : '#40000000');
      } else {
        barTint = this.glassLevel === 0 ? '#26FFFFFF' : (this.glassLevel === 2 ? '#66FFFFFF' : '#40FFFFFF');
      }
      this.glassBar = new uiMaterial.ImmersiveMaterial({
        style: barStyle,
        materialColor: barTint,
        applyShadow: true,
        interactive: true,
        lightEffect: { color: Color.White }
      });
    } else {
      this.hasGlass = false;
      this.glassBar = undefined;
    }
  }

  build() {
    Stack() {
      if (this.settingsOpen) {
        this.SettingsDemo()
      } else if (this.composeOpen) {
        this.ComposeDemo()
      } else if (this.detailOpen) {
        this.DetailDemo()
      } else {
        this.MainDemo()
      }
      if (this.previewOpen) {
        this.ImageViewer()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBg())
    .onAreaChange((oldValue: Area, newValue: Area) => {
      this.pageWidth = this.areaNumber(newValue.width);
      this.pageHeight = this.areaNumber(newValue.height);
      const ox: Length | undefined = newValue.globalPosition.x;
      const oy: Length | undefined = newValue.globalPosition.y;
      if (ox !== undefined) {
        this.pageOriginX = this.areaNumber(ox);
      }
      if (oy !== undefined) {
        this.pageOriginY = this.areaNumber(oy);
      }
    })
    .clip(true)
  }

  @Builder
  MainDemo() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        // 用 Stack 让 Tab 切换时新旧页面重叠做淡入淡出/上滑，避免布局跳动
        Stack() {
          if (this.demoTab === 0) {
            this.FeedDemo()
          } else if (this.demoTab === 1) {
            this.SearchDemo()
          } else if (this.demoTab === 2) {
            this.NoticeDemo()
          } else {
            this.MeDemo()
          }
        }
        .width('100%')
        .layoutWeight(1)
        .clip(true)
      }
      .width('100%')
      .height('100%')

      Row() {
        this.DemoTab('关注', 0)
        this.DemoTab('搜索', 1)
        Column() {
          this.ComposeButton()
        }
        .layoutWeight(1)
        .height('100%')
        .justifyContent(FlexAlign.Center)
        this.DemoTab('通知', 2)
        this.DemoTab('我', 3)
      }
      .width('90%')
      .height(60)
      .margin({ bottom: 16 })
      .borderRadius(30)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
      .backgroundBlurStyle(this.hasGlass ? BlurStyle.NONE : this.cardBlur())
        .linearGradient({
          angle: 180,
          colors: this.hasGlass
            ? [['#00000000', 0.0], ['#00000000', 1.0]]
            : (this.darkNow()
              ? [['#733A3A40', 0.0], ['#401F1F22', 0.35], ['#26141416', 0.72], ['#3D2C2C2E', 1.0]]
              : [['#B8FFFFFF', 0.0], ['#5CFFFFFF', 0.32], ['#33E6EEF8', 0.72], ['#4DFFFFFF', 1.0]])
        })
      .border({ width: 2, color: this.hasGlass ? Color.Transparent : this.barBorder() })
      .shadow({ radius: 34, color: this.darkNow() ? '#73000000' : '#40101828', offsetY: 14 })
      .systemMaterial(this.glassBar)
    }
    .width('100%')
    .height('100%')
    .transition(this.scaleTransition(0.97))
  }

  @Builder
  DemoTab(title: string, index: number) {
    Column() {
      if (index === 0) {
        this.LineIcon('home', 22, this.demoTab === index ? this.tc('#111111') : this.tc('#888888'))
      } else if (index === 1) {
        this.LineIcon('search', 22, this.demoTab === index ? this.tc('#111111') : this.tc('#888888'))
      } else if (index === 2) {
        this.LineIcon('bell', 22, this.demoTab === index ? this.tc('#111111') : this.tc('#888888'))
      } else {
        this.LineIcon('user', 22, this.demoTab === index ? this.tc('#111111') : this.tc('#888888'))
      }
      Text(title)
        .fontSize(11)
        .margin({ top: 3 })
        .fontColor(this.demoTab === index ? this.tc('#111111') : this.tc('#888888'))
        .fontWeight(this.demoTab === index ? FontWeight.Medium : FontWeight.Normal)
      Divider()
        .width(16)
        .strokeWidth(2.5)
        .color(this.isYellow() ? '#FFD60A' : this.accentBg())
        .margin({ top: 3 })
        .opacity(this.demoTab === index ? 1 : 0)
        .scale({ x: this.demoTab === index ? 1 : 0.3, y: 1 })
        .animation({ duration: this.animEnabled ? 140 : 0, curve: Curve.FastOutSlowIn })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.demoTab = index;
    })
  }

  // 底栏中间的发布按钮：主题强调色圆形 + 对比色加号
  @Builder
  ComposeButton() {
    Stack() {
      SymbolGlyph($r('sys.symbol.plus'))
        .fontSize(24)
        .fontColor([this.isYellow() ? '#111111' : this.onAccent()])
        .fontWeight(FontWeight.Bold)
    }
    .width(46)
    .height(46)
    .borderRadius(23)
    .backgroundColor(this.isYellow() ? '#FFD60A' : this.accentBg())
    .shadow({ radius: 10, color: this.accentShadow(), offsetY: 3 })
    .onClick(() => {
      this.composeText = '';
      this.composeTopicId = '';
      this.composeOpen = true;
    })
  }

  @Builder
  Avatar(text: string, size: number) {
    Text(text)
      .width(size).height(size).borderRadius(size / 2)
      .backgroundColor(this.accentBg()).fontColor(this.onAccent())
      .fontSize(size / 2).textAlign(TextAlign.Center)
  }

  @Builder
  AvatarImg(img: Resource, size: number) {
    Image(img)
      .width(size)
      .height(size)
      .borderRadius(size / 2)
      .objectFit(ImageFit.Cover)
      .border({ width: 1.5, color: this.cardBorder() })
  }

  // 统一吐司提示：用 UIContext 的 PromptAction（旧 promptAction.showToast 已废弃），并捕获异常
  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (err) {
      // 忽略弹窗异常
    }
  }
  @Builder
  Glyph(icon: Resource, size: number, color: string) {
    SymbolGlyph(icon)
      .fontSize(size)
      .fontColor([color])
      .fontWeight(FontWeight.Medium)
  }

  // 系统线条图标：heart / heart_fill / comment / repost / home / search / bell / user
  @Builder
  LineIcon(kind: string, size: number, color: string) {
    if (kind === 'heart') {
      this.Glyph($r('sys.symbol.heart'), size, color)
    } else if (kind === 'heart_fill') {
      this.Glyph($r('sys.symbol.heart_fill'), size, color)
    } else if (kind === 'comment') {
      this.Glyph($r('sys.symbol.message'), size, color)
    } else if (kind === 'repost') {
      this.Glyph($r('sys.symbol.arrowshape_turn_up_right'), size, color)
    } else if (kind === 'home') {
      this.Glyph($r('sys.symbol.house'), size, color)
    } else if (kind === 'search') {
      this.Glyph($r('sys.symbol.magnifyingglass'), size, color)
    } else if (kind === 'bell') {
      this.Glyph($r('sys.symbol.bell'), size, color)
    } else {
      this.Glyph($r('sys.symbol.person'), size, color)
    }
  }

  @Builder
  FeedHeader() {
    Row() {
      Column() {
        Text('关注').fontSize(26).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
        Text('看看即友们的新鲜事').fontSize(12).fontColor(this.tc('#999999')).margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)

      Blank()

      Row({ space: 5 }) {
        SymbolGlyph($r('sys.symbol.arrow_clockwise'))
          .fontSize(15)
          .fontColor([this.tc('#111111')])
          .fontWeight(FontWeight.Medium)
        Text('刷新').fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111'))
      }
      .padding({ left: 12, right: 12, top: 7, bottom: 7 })
      .borderRadius(18)
      .backgroundColor(this.barBg())
      .backgroundBlurStyle(this.cardBlur())
      .linearGradient({
        angle: 180,
        colors: this.darkNow()
          ? [['#993A3A3E', 0.0], ['#4D202022', 1.0]]
          : [['#D9FFFFFF', 0.0], ['#80E8EDF5', 1.0]]
      })
      .border({ width: 1.5, color: this.cardBorder() })
      .shadow({ radius: 14, color: this.cardShadow(), offsetY: 5 })
      .onClick(() => {
        this.toast('已刷新（演示数据）');
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 8 })
  }

  @Builder
  FeedDemo() {
    Column() {
      this.FeedHeader()
      Scroll() {
        Column() {

        // 第 1 张演示卡片
        Column() {
          Row() {
            this.AvatarImg($r('app.media.avatar_design'), 36)
            Column() {
              Text('枝间设计组').fontSize(15).fontWeight(FontWeight.Medium)
                .fontColor(this.tc('#111111'))
              Text('#界面设计').fontSize(12).fontColor(this.accentInk()).margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .margin({ left: 8 })
            .layoutWeight(1)
            Text('3小时前').fontSize(12).fontColor(this.tc('#999999'))
          }
          .width('100%')

          Text('你希望枝间的下一个版本增加什么功能？这里是非官方第三方客户端的界面预览，用演示数据展示关注流、详情、评论、搜索和通知。')
            .fontSize(15).lineHeight(22).margin({ top: 10 }).width('100%')
            .fontColor(this.tc('#111111'))

          Flex({ wrap: FlexWrap.Wrap }) {
            Stack() {
              if (!(this.previewOpen && this.previewKey === 'feed1_img1')) {
                Image($r('app.media.design_ui_1')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(10)
                  .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                  .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.design_ui_1'), 'feed1_img1', event); })
              }
            }
            .width(100).height(100).margin(4)
            Stack() {
              if (!(this.previewOpen && this.previewKey === 'feed1_img2')) {
                Image($r('app.media.design_ui_2')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(10)
                  .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                  .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.design_ui_2'), 'feed1_img2', event); })
              }
            }
            .width(100).height(100).margin(4)
            Stack() {
              if (!(this.previewOpen && this.previewKey === 'feed1_img3')) {
                Image($r('app.media.design_detail')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(10)
                  .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                  .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.design_detail'), 'feed1_img3', event); })
              }
            }
            .width(100).height(100).margin(4)
          }
          .margin({ top: 6 })

          Row() {
            Row({ space: 6 }) {
              this.LineIcon(this.feed1Liked ? 'heart_fill' : 'heart', 20, this.feed1Liked ? this.tc('#E5484D') : this.tc('#888888'))
              Text(String(this.feed1Likes))
                .fontSize(13)
                .fontColor(this.feed1Liked ? this.tc('#E5484D') : this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            .onClick(() => {
              this.feed1Liked = !this.feed1Liked;
              this.feed1Likes = this.feed1Likes + (this.feed1Liked ? 1 : -1);
            })
            Row({ space: 6 }) {
              this.LineIcon('comment', 20, this.tc('#888888'))
              Text('24').fontSize(13).fontColor(this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            Row({ space: 6 }) {
              this.LineIcon('repost', 20, this.tc('#888888'))
              Text('6').fontSize(13).fontColor(this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .margin({ top: 12 })
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.cardBg())
        .backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
        .border({ width: 1.5, color: this.cardBorder() })
        .borderRadius(16)
        .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
        .alignItems(HorizontalAlign.Start)
        .onClick(() => {
          this.detailOpen = true;
        })

        // 第 2 张演示卡片
        Column() {
          Row() {
            this.AvatarImg($r('app.media.avatar_xiaobei'), 36)
            Column() {
              Text('即友小北').fontSize(15).fontWeight(FontWeight.Medium)
                .fontColor(this.tc('#111111'))
              Text('#今日随手拍').fontSize(12).fontColor(this.accentInk()).margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .margin({ left: 8 })
            .layoutWeight(1)
            Text('昨天').fontSize(12).fontColor(this.tc('#999999'))
          }
          .width('100%')

          Text('周五下班路上的晚霞，随手记录一下。')
            .fontSize(15).lineHeight(22).margin({ top: 10 }).width('100%')
            .fontColor(this.tc('#111111'))

          Stack() {
            if (!(this.previewOpen && this.previewKey === 'feed2_sunset')) {
              Image($r('app.media.post_sunset')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(10)
                .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.post_sunset'), 'feed2_sunset', event); })
            }
          }
          .width('100%').height(170).margin({ top: 8 })

          Row() {
            Row({ space: 6 }) {
              this.LineIcon(this.feed2Liked ? 'heart_fill' : 'heart', 20, this.feed2Liked ? this.tc('#E5484D') : this.tc('#888888'))
              Text(String(this.feed2Likes))
                .fontSize(13)
                .fontColor(this.feed2Liked ? this.tc('#E5484D') : this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            .onClick(() => {
              this.feed2Liked = !this.feed2Liked;
              this.feed2Likes = this.feed2Likes + (this.feed2Liked ? 1 : -1);
            })
            Row({ space: 6 }) {
              this.LineIcon('comment', 20, this.tc('#888888'))
              Text('8').fontSize(13).fontColor(this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            Row({ space: 6 }) {
              this.LineIcon('repost', 20, this.tc('#888888'))
              Text('2').fontSize(13).fontColor(this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .margin({ top: 12 })
        }
        .width('100%')
        .padding(14)
        .margin({ top: 10 })
        .backgroundColor(this.cardBg())
        .backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
        .border({ width: 1.5, color: this.cardBorder() })
        .borderRadius(16)
        .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
        .alignItems(HorizontalAlign.Start)
        .onClick(() => {
          this.detailOpen = true;
        })
        // 底部占位：内容可以滚动到悬浮底栏下方，收尾时最后一张卡片仍能完整露出
        Column()
          .width('100%')
          .height(104)
      }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4 })
      }
      .width('100%')
      .layoutWeight(1)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .transition(this.tabTransition())
  }

  private demoSubmitPost(): void {
    const content: string = this.composeText.trim();
    if (content === '') {
      this.toast('请输入动态内容');
      return;
    }
    if (this.composeSending) {
      return;
    }
    this.composeSending = true;
    // 演示：模拟一小段发送过程，然后返回关注流
    setTimeout(() => {
      this.composeSending = false;
      this.composeText = '';
      this.composeTopicId = '';
      this.composeOpen = false;
      this.demoTab = 0;
      this.toast('发布成功（演示模式，不会实际发布）');
    }, 600);
  }

  @Builder
  ComposeDemo() {
    Column() {
      Row() {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(20).fontColor([this.accentInk()])
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent).accessibilityText('取消').onClick(() => {
          this.composeOpen = false;
        })
        Text('发布动态').fontSize(17).fontWeight(FontWeight.Bold).margin({ left: 12 })
          .fontColor(this.tc('#111111'))
        Blank()
        Button(this.composeSending ? '发布中' : '发布')
          .height(34)
          .fontSize(13)
          .backgroundColor(this.accentBg())
          .fontColor(this.onAccent())
          .enabled(!this.composeSending)
          .onClick(() => {
            this.demoSubmitPost();
          })
      }
      .width('92%')
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .margin({ top: 10, bottom: 6 })
      .borderRadius(24)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
      .backgroundBlurStyle(this.hasGlass ? BlurStyle.NONE : this.cardBlur())
        .linearGradient({
          angle: 180,
          colors: this.hasGlass
            ? [['#00000000', 0.0], ['#00000000', 1.0]]
            : (this.darkNow()
              ? [['#733A3A40', 0.0], ['#401F1F22', 0.35], ['#26141416', 0.72], ['#3D2C2C2E', 1.0]]
              : [['#B8FFFFFF', 0.0], ['#5CFFFFFF', 0.32], ['#33E6EEF8', 0.72], ['#4DFFFFFF', 1.0]])
        })
      .border({ width: 2, color: this.hasGlass ? Color.Transparent : this.barBorder() })
      .shadow({ radius: 28, color: this.darkNow() ? '#73000000' : '#38101828', offsetY: 10 })
      .systemMaterial(this.glassBar)

      Column() {
        TextArea({ placeholder: '分享此刻的想法…（演示模式，不会真正发布）', text: this.composeText })
          .width('100%')
          .height(180)
          .fontColor(this.tc('#111111'))
          .placeholderColor(this.tc('#999999'))
          .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
          .borderRadius(10)
          .onChange((value: string) => {
            this.composeText = value;
          })
        TextInput({ placeholder: '圈子 ID（可选，填了就是发到该圈子）', text: this.composeTopicId })
          .width('100%')
          .height(40)
          .fontColor(this.tc('#111111'))
          .placeholderColor(this.tc('#999999'))
          .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
          .borderRadius(10)
          .margin({ top: 10 })
          .onChange((value: string) => {
            this.composeTopicId = value;
          })
        Text('提示：这是界面预览页的演示交互，不会真的发动态；真实发布请运行 pages/Index 并登录。')
          .fontSize(11).fontColor(this.tc('#999999')).margin({ top: 8 }).width('100%')
      }
      .width('100%')
      .padding(14)
      .margin({ top: 8 })
      .backgroundColor(this.cardBg())
      .backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
      .border({ width: 1.5, color: this.cardBorder() })
      .borderRadius(16)
      .shadow({ radius: 24, color: this.cardShadow(), offsetY: 8 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 12, right: 12 })
    .transition(this.slideYTransition())
  }

  @Builder
  DetailDemo() {
    Column() {
      Row() {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(20).fontColor([this.accentInk()])
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent).accessibilityText('返回').onClick(() => {
          this.detailOpen = false;
        })
        Text('动态详情').fontSize(17).fontWeight(FontWeight.Bold).margin({ left: 12 })
          .fontColor(this.tc('#111111'))
        Blank()
      }
      .width('92%')
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .margin({ top: 10, bottom: 6 })
      .borderRadius(24)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
      .backgroundBlurStyle(this.hasGlass ? BlurStyle.NONE : this.cardBlur())
        .linearGradient({
          angle: 180,
          colors: this.hasGlass
            ? [['#00000000', 0.0], ['#00000000', 1.0]]
            : (this.darkNow()
              ? [['#733A3A40', 0.0], ['#401F1F22', 0.35], ['#26141416', 0.72], ['#3D2C2C2E', 1.0]]
              : [['#B8FFFFFF', 0.0], ['#5CFFFFFF', 0.32], ['#33E6EEF8', 0.72], ['#4DFFFFFF', 1.0]])
        })
      .border({ width: 2, color: this.hasGlass ? Color.Transparent : this.barBorder() })
      .shadow({ radius: 28, color: this.darkNow() ? '#73000000' : '#38101828', offsetY: 10 })
      .systemMaterial(this.glassBar)

      Scroll() {
        Column() {
          Column() {
            Row() {
              this.AvatarImg($r('app.media.avatar_design'), 40)
              Column() {
                Text('枝间设计组').fontSize(16).fontWeight(FontWeight.Medium)
                  .fontColor(this.tc('#111111'))
                Text('#界面设计').fontSize(12).fontColor(this.accentInk()).margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 10 })
              .layoutWeight(1)
              Text('3小时前').fontSize(12).fontColor(this.tc('#999999'))
            }
            .width('100%')

            Text('你希望枝间的下一个版本增加什么功能？这里是非官方第三方客户端的界面预览，用演示数据展示关注流、详情、评论、搜索和通知。')
              .fontSize(16).lineHeight(24).margin({ top: 12 }).width('100%')
              .fontColor(this.tc('#111111'))

            Flex({ wrap: FlexWrap.Wrap }) {
              Stack() {
                if (!(this.previewOpen && this.previewKey === 'detail_img1')) {
                  Image($r('app.media.design_ui_1')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(10)
                    .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                    .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.design_ui_1'), 'detail_img1', event); })
                }
              }
              .width(104).height(104).margin(4)
              Stack() {
                if (!(this.previewOpen && this.previewKey === 'detail_img2')) {
                  Image($r('app.media.design_ui_2')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(10)
                    .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                    .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.design_ui_2'), 'detail_img2', event); })
                }
              }
              .width(104).height(104).margin(4)
              Stack() {
                if (!(this.previewOpen && this.previewKey === 'detail_img3')) {
                  Image($r('app.media.design_detail')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(10)
                    .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                    .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.design_detail'), 'detail_img3', event); })
                }
              }
              .width(104).height(104).margin(4)
            }
            .margin({ top: 8 })

            Row() {
              Row({ space: 6 }) {
                this.LineIcon(this.feed1Liked ? 'heart_fill' : 'heart', 21, this.feed1Liked ? this.tc('#E5484D') : this.tc('#666666'))
                Text(String(this.feed1Likes))
                  .fontSize(14)
                  .fontColor(this.feed1Liked ? this.tc('#E5484D') : this.tc('#666666'))
              }
              .layoutWeight(1)
              .justifyContent(FlexAlign.Center)
              .padding({ top: 6, bottom: 6 })
              .onClick(() => {
                this.feed1Liked = !this.feed1Liked;
                this.feed1Likes = this.feed1Likes + (this.feed1Liked ? 1 : -1);
              })
              Row({ space: 6 }) {
                this.LineIcon('comment', 20, this.tc('#666666'))
                Text('24').fontSize(14).fontColor(this.tc('#666666'))
              }
              .layoutWeight(1)
              .justifyContent(FlexAlign.Center)
              Row({ space: 6 }) {
                this.LineIcon('repost', 20, this.tc('#999999'))
                Text('6').fontSize(13).fontColor(this.tc('#999999'))
              }
              .layoutWeight(1)
              .justifyContent(FlexAlign.Center)
            }
            .width('100%')
            .margin({ top: 14 })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.cardBg())
          .backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(16)
          .shadow({ radius: 24, color: this.cardShadow(), offsetY: 8 })
          .alignItems(HorizontalAlign.Start)

          Row() {
            TextInput({ placeholder: '写评论…', text: '' })
              .layoutWeight(1)
              .height(40)
          .fontColor(this.tc('#111111'))
          .placeholderColor(this.tc('#999999'))
          .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
          .borderRadius(10)
            Button('发送')
              .height(40)
              .margin({ left: 8 })
              .backgroundColor(this.accentBg())
              .fontColor(this.onAccent())
          }
          .width('100%')
          .margin({ top: 10 })

          Column() {
            Text('评论').fontSize(15).fontWeight(FontWeight.Bold).width('100%').margin({ bottom: 6 })
              .fontColor(this.tc('#111111'))

            Row() {
              this.AvatarImg($r('app.media.avatar_xiaobei'), 30)
              Column() {
                Row() {
                  Text('即友 A').fontSize(13).fontWeight(FontWeight.Medium)
                    .fontColor(this.tc('#111111'))
                  Blank()
                  Text('2小时前').fontSize(11).fontColor(this.tc('#999999'))
                }
                .width('100%')
                Text('这两只小鸟真可爱，喜欢森林绿。').fontSize(14).margin({ top: 4 }).width('100%')
                  .fontColor(this.tc('#111111'))
              }
              .layoutWeight(1)
              .margin({ left: 8 })
              .alignItems(HorizontalAlign.Start)

              Row({ space: 4 }) {
                this.LineIcon(this.demoComment1Liked ? 'heart_fill' : 'heart', 16,
                  this.demoComment1Liked ? this.tc('#E5484D') : this.tc('#999999'))
                Text(String(this.demoComment1Likes)).fontSize(11)
                  .fontColor(this.demoComment1Liked ? this.tc('#E5484D') : this.tc('#999999'))
              }
              .margin({ left: 10 })
              .padding({ left: 4, right: 2, top: 8, bottom: 8 })
              .onClick(() => {
                this.demoComment1Liked = !this.demoComment1Liked;
                this.demoComment1Likes = this.demoComment1Likes + (this.demoComment1Liked ? 1 : -1);
              })
            }
            .width('100%')
            .padding({ top: 10, bottom: 10 })
            .border({ width: { bottom: 0.5 }, color: this.pc('#EEEEEE', '#3A3A3C') })

            Row() {
              this.AvatarImg($r('app.media.avatar_me'), 30)
              Column() {
                Row() {
                  Text('即友 B').fontSize(13).fontWeight(FontWeight.Medium)
                    .fontColor(this.tc('#111111'))
                  Blank()
                  Text('1小时前').fontSize(11).fontColor(this.tc('#999999'))
                }
                .width('100%')
                Text('界面很干净，原生鸿蒙的感觉。').fontSize(14).margin({ top: 4 }).width('100%')
                  .fontColor(this.tc('#111111'))
              }
              .layoutWeight(1)
              .margin({ left: 8 })
              .alignItems(HorizontalAlign.Start)

              Row({ space: 4 }) {
                this.LineIcon(this.demoComment2Liked ? 'heart_fill' : 'heart', 16,
                  this.demoComment2Liked ? this.tc('#E5484D') : this.tc('#999999'))
                Text(String(this.demoComment2Likes)).fontSize(11)
                  .fontColor(this.demoComment2Liked ? this.tc('#E5484D') : this.tc('#999999'))
              }
              .margin({ left: 10 })
              .padding({ left: 4, right: 2, top: 8, bottom: 8 })
              .onClick(() => {
                this.demoComment2Liked = !this.demoComment2Liked;
                this.demoComment2Likes = this.demoComment2Likes + (this.demoComment2Liked ? 1 : -1);
              })
            }
            .width('100%')
            .padding({ top: 10, bottom: 10 })
          }
          .width('100%')
          .padding(14)
          .margin({ top: 10, bottom: 24 })
          .backgroundColor(this.cardBg())
          .backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(16)
          .shadow({ radius: 24, color: this.cardShadow(), offsetY: 8 })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4 })
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .transition(this.slideXTransition())
  }

  @Builder
  SearchDemo() {
    Column() {
      Row() {
        TextInput({ placeholder: '搜索动态 / 用户 / 圈子', text: '' })
          .layoutWeight(1)
          .height(40)
          .fontColor(this.tc('#111111'))
          .placeholderColor(this.tc('#999999'))
          .backgroundColor(this.pc('#F4F4F6', '#2C2C2E'))
          .borderRadius(10)
        Button('搜索')
          .height(40)
          .margin({ left: 8 })
          .backgroundColor(this.accentBg())
          .fontColor(this.onAccent())
      }
      .width('92%')
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .margin({ top: 6, bottom: 4 })
      .borderRadius(24)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
      .backgroundBlurStyle(this.hasGlass ? BlurStyle.NONE : this.cardBlur())
        .linearGradient({
          angle: 180,
          colors: this.hasGlass
            ? [['#00000000', 0.0], ['#00000000', 1.0]]
            : (this.darkNow()
              ? [['#733A3A40', 0.0], ['#401F1F22', 0.35], ['#26141416', 0.72], ['#3D2C2C2E', 1.0]]
              : [['#B8FFFFFF', 0.0], ['#5CFFFFFF', 0.32], ['#33E6EEF8', 0.72], ['#4DFFFFFF', 1.0]])
        })
      .border({ width: 2, color: this.hasGlass ? Color.Transparent : this.barBorder() })
      .shadow({ radius: 28, color: this.darkNow() ? '#73000000' : '#38101828', offsetY: 10 })
      .systemMaterial(this.glassBar)

      Scroll() {
        Column() {
          Text('动态（2）').fontSize(14).fontWeight(FontWeight.Bold).width('100%').margin({ top: 8, bottom: 6 })
            .fontColor(this.tc('#111111'))

          Column() {
            Row() {
              this.AvatarImg($r('app.media.avatar_design'), 32)
              Text('枝间设计组').fontSize(13).fontWeight(FontWeight.Medium).margin({ left: 8 })
                .fontColor(this.tc('#111111'))
              Blank()
              Text('3小时前').fontSize(11).fontColor(this.tc('#999999'))
            }
            .width('100%')
            Text('你希望枝间的下一个版本增加什么功能？').fontSize(14).margin({ top: 6 }).width('100%')
              .fontColor(this.tc('#111111'))
          }
          .width('100%').padding(12).backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(14).shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .margin({ bottom: 8 }).alignItems(HorizontalAlign.Start)
          .onClick(() => {
            this.detailOpen = true;
          })

          Text('用户（1）').fontSize(14).fontWeight(FontWeight.Bold).width('100%').margin({ top: 10, bottom: 6 })
            .fontColor(this.tc('#111111'))
          Row() {
            this.AvatarImg($r('app.media.avatar_xiaobei'), 36)
            Column() {
              Text('即友小北').fontSize(14).fontWeight(FontWeight.Medium)
                .fontColor(this.tc('#111111'))
              Text('@xiaobei · 1280 粉丝').fontSize(11).fontColor(this.tc('#999999'))
              Text('喜欢拍照和记录生活').fontSize(12).fontColor(this.tc('#666666')).margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .margin({ left: 10 })
            .layoutWeight(1)
          }
          .width('100%').padding(10).backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(14).shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .margin({ bottom: 8 })

          Text('圈子（1）').fontSize(14).fontWeight(FontWeight.Bold).width('100%').margin({ top: 10, bottom: 6 })
            .fontColor(this.tc('#111111'))
          Column() {
            Text('界面设计').fontSize(14).fontWeight(FontWeight.Medium).width('100%')
              .fontColor(this.tc('#111111'))
            Text('id：5555a1b2c3d4e5f6 · 12.3 万人关注').fontSize(11).fontColor(this.tc('#999999')).width('100%').margin({ top: 2 })
            Text('聊聊产品界面、交互与视觉。').fontSize(12).fontColor(this.tc('#666666')).width('100%').margin({ top: 4 })
          }
          .width('100%').padding(10).backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(14).shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .margin({ bottom: 8 }).alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 12, right: 12, bottom: 96 })
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding({ top: 10 })
    .transition(this.tabTransition())
  }

  @Builder
  NoticeDemo() {
    Column() {
      Row() {
        Text('通知').fontSize(14).fontColor(this.tc('#666666'))
        Text('未读 2').fontSize(12).fontColor(this.tc('#E5484D')).margin({ left: 8 })
        Blank()
        Text('刷新').fontSize(13).fontColor(this.accentInk())
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 4, bottom: 4 })

      List({ space: 8 }) {
        ListItem() {
          Column() {
            Row() {
              Text('即友 A').fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor(this.tc('#111111'))
              Text('评论了你').fontSize(13).fontColor(this.tc('#666666')).margin({ left: 6 })
              Blank()
              Text('2小时前').fontSize(11).fontColor(this.tc('#999999'))
            }
            .width('100%')
            Text('这两只小鸟真可爱，喜欢森林绿。').fontSize(13).fontColor(this.tc('#333333')).margin({ top: 4 }).width('100%')
          }
          .width('100%').padding(12).backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(14).shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)
        }
        ListItem() {
          Column() {
            Row() {
              Text('即友 B').fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor(this.tc('#111111'))
              Text('赞了你').fontSize(13).fontColor(this.tc('#666666')).margin({ left: 6 })
              Blank()
              Text('1小时前').fontSize(11).fontColor(this.tc('#999999'))
            }
            .width('100%')
            Text('界面很干净，原生鸿蒙的感觉。').fontSize(13).fontColor(this.tc('#333333')).margin({ top: 4 }).width('100%')
          }
          .width('100%').padding(12).backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() })
          .borderRadius(14).shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .height('100%')
      .layoutWeight(1)
      .padding({ left: 12, right: 12, bottom: 92 })
    }
    .width('100%')
    .height('100%')
    .padding({ top: 10 })
    .transition(this.tabTransition())
  }

  @Builder
  SettingsDemo() {
    Column() {
      Row() {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(20).fontColor([this.accentInk()])
        }.width(40).height(40).padding(0).backgroundColor(Color.Transparent).accessibilityText('返回').onClick(() => {
          this.settingsOpen = false;
        })
        Text('设置').fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111')).margin({ left: 12 })
        Blank()
      }
      .width('92%')
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .margin({ top: 10, bottom: 6 })
      .borderRadius(24)
      .backgroundColor(this.hasGlass ? Color.Transparent : this.panelBg())
      .backgroundBlurStyle(this.hasGlass ? BlurStyle.NONE : this.cardBlur())
        .linearGradient({
          angle: 180,
          colors: this.hasGlass
            ? [['#00000000', 0.0], ['#00000000', 1.0]]
            : (this.darkNow()
              ? [['#733A3A40', 0.0], ['#401F1F22', 0.35], ['#26141416', 0.72], ['#3D2C2C2E', 1.0]]
              : [['#B8FFFFFF', 0.0], ['#5CFFFFFF', 0.32], ['#33E6EEF8', 0.72], ['#4DFFFFFF', 1.0]])
        })
      .border({ width: 2, color: this.hasGlass ? Color.Transparent : this.barBorder() })
      .shadow({ radius: 28, color: this.darkNow() ? '#73000000' : '#38101828', offsetY: 10 })
      .systemMaterial(this.glassBar)

      Scroll() {
        Column() {
          // 外观
          Column() {
            Text('深浅色模式').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111')).width('100%')
            Text('选择「跟随系统」时会读取设备的深色模式设置（随下次启动生效）').fontSize(11).fontColor(this.tc('#999999')).width('100%').margin({ top: 4 })
            Row({ space: 8 }) {
              this.ChoiceChip('跟随系统', this.themeMode === 'system', 'theme', 'system')
              this.ChoiceChip('浅色', this.themeMode === 'light', 'theme', 'light')
              this.ChoiceChip('深色', this.themeMode === 'dark', 'theme', 'dark')
            }
            .width('100%')
            .margin({ top: 12 })
          }
          .width('100%').padding(14)
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)

          // 主题配色
          Column() {
            Text('主题配色').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111')).width('100%')
            AccentPicker({ current: this.accentStyle, dark: this.darkNow(),
              onPick: (key: string) => { this.applyAccent(key); } })
          }
          .width('100%').padding(14).margin({ top: 10 })
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)

          // 玻璃强度
          Column() {
            Text('玻璃强度').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111')).width('100%')
            Text('统一调整悬浮栏、卡片、弹层的模糊与磨砂程度，共三档').fontSize(11).fontColor(this.tc('#999999')).width('100%').margin({ top: 4 })
            Row({ space: 8 }) {
              this.ChoiceChip('清透', this.glassLevel === 0, 'glass', '0')
              this.ChoiceChip('标准', this.glassLevel === 1, 'glass', '1')
              this.ChoiceChip('浓厚', this.glassLevel === 2, 'glass', '2')
            }
            .width('100%')
            .margin({ top: 12 })
            Text(this.glassHint()).fontSize(11).fontColor(this.tc('#999999')).width('100%').margin({ top: 8 })
          }
          .width('100%').padding(14).margin({ top: 10 })
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)

          // 动效
          Row() {
            Column() {
              Text('页面切换动画').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.tc('#111111'))
              Text('关闭后，页面与 Tab 切换立即显示，不再滑入或淡入').fontSize(11).fontColor(this.tc('#999999')).margin({ top: 4 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.animEnabled })
              .selectedColor(this.isYellow() ? '#FFD60A' : this.accentBg())
              .onChange((isOn: boolean) => {
                this.animEnabled = isOn;
              })
          }
          .width('100%').padding(14).margin({ top: 10 })
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })

          // 其他
          Column() {
            Row() {
              Text('重置为默认设置').fontSize(14).fontColor(this.tc('#111111'))
              Blank()
              Text('恢复').fontSize(13).fontColor(this.accentInk())
            }
            .width('100%')
            .padding({ top: 4, bottom: 10 })
            .onClick(() => {
              this.resetSettings();
            })
            Text('默认：跟随系统 · 森林绿配色 · 浓厚玻璃 · 切换动画开').fontSize(11).fontColor(this.tc('#999999')).width('100%')
            Divider().strokeWidth(0.5).color(this.pc('#E5E5EA', '#3A3A3C')).margin({ top: 12, bottom: 12 })
            Text('关于').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.tc('#111111')).width('100%')
            Text('枝间 v1.3.1 · 本地界面预览，演示设置不会保存。')
              .fontSize(11).fontColor(this.tc('#999999')).width('100%').margin({ top: 6 })
          }
          .width('100%').padding(14).margin({ top: 10 })
          .backgroundColor(this.cardBg()).backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
          .border({ width: 1.5, color: this.cardBorder() }).borderRadius(16)
          .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
          .alignItems(HorizontalAlign.Start)

          // 退出登录（从「我」页移到设置页；预览页只提示演示）
          Button('退出登录')
            .width('100%')
            .height(44)
            .margin({ top: 10, bottom: 30 })
            .backgroundColor(this.cardBg())
            .backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
            .border({ width: 1.5, color: this.cardBorder() })
            .borderRadius(16)
            .fontColor(this.tc('#D93025'))
            .fontSize(15)
            .onClick(() => {
              this.toast('演示模式：正式 App 中会退出登录并回到扫码页');
            })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 24 })
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .transition(this.slideXTransition())
  }

  @Builder
  ChoiceChip(label: string, selected: boolean, kind: string, value: string) {
    Button(label, { type: ButtonType.Capsule }).padding(0)
      .fontSize(13)
      .fontWeight(selected ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(selected ? this.onAccent() : this.tc('#666666'))
      .height(36)
      .layoutWeight(1)
      .borderRadius(18)
      .backgroundColor(selected ? this.accentBg() : this.pc('#F0F0F2', '#2C2C2E'))
      .onClick(() => {
        if (kind === 'theme') {
          this.applyTheme(value);
        } else if (kind === 'accent') {
          this.applyAccent(value);
        } else if (kind === 'glass') {
          const level: number = value === '2' ? 2 : (value === '0' ? 0 : 1);
          this.applyGlass(level);
        }
      })
  }

  private glassHint(): string {
    if (this.glassLevel === 0) { return '当前：清透 —— 标准模糊、更通透'; }
    if (this.glassLevel === 2) { return '当前：浓厚 —— 最强模糊、更重磨砂'; }
    return '当前：标准 —— 超强模糊 + 半透明磨砂玻璃';
  }

  @Builder
  MeDemo() {
    Scroll() {
      Column() {
        Row() {
          this.AvatarImg($r('app.media.avatar_me'), 56)
          Column() {
            Text('枝间用户').fontSize(18).fontWeight(FontWeight.Bold)
              .fontColor(this.tc('#111111'))
            Text('@branch_reader').fontSize(12).fontColor(this.tc('#999999')).margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 12 })
          Blank()
          Button({ type: ButtonType.Circle }) {
            SymbolGlyph($r('sys.symbol.gearshape')).fontSize(21).fontColor([this.tc('#111111')])
          }.width(44).height(44).padding(0).accessibilityText('设置')
            .backgroundColor(this.hasGlass ? Color.Transparent : this.barBg())
            .backgroundBlurStyle(this.hasGlass ? BlurStyle.NONE : this.cardBlur())
            .border({ width: 1, color: this.barBorder() })
            .systemMaterial(this.glassBar)
            .onClick(() => {
              this.settingsOpen = true;
            })
        }
        .width('100%')

        Text('这里是个人简介区域，展示昵称、用户名、简介和关注/粉丝/动态数据。')
          .fontSize(13).fontColor(this.tc('#555555')).margin({ top: 10 }).width('100%')

        Row() {
          Column() {
            Text('23').fontSize(17).fontWeight(FontWeight.Bold)
              .fontColor(this.tc('#111111'))
            Text('关注').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
          }
          .layoutWeight(1)
          Column() {
            Text('1280').fontSize(17).fontWeight(FontWeight.Bold)
              .fontColor(this.tc('#111111'))
            Text('粉丝').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
          }
          .layoutWeight(1)
          Column() {
            Text('45').fontSize(17).fontWeight(FontWeight.Bold)
              .fontColor(this.tc('#111111'))
            Text('动态').fontSize(12).fontColor(this.tc('#888888')).margin({ top: 2 })
          }
          .layoutWeight(1)
        }
        .width('100%')
        .margin({ top: 16 })

        // 我的动态：两条演示数据，查看排版
        Row() {
          Text('我的动态').fontSize(15).fontWeight(FontWeight.Bold)
            .fontColor(this.tc('#111111'))
          Blank()
          Text('最近 2 条').fontSize(12).fontColor(this.tc('#999999'))
        }
        .width('100%')
        .margin({ top: 22, bottom: 8 })

        // 我的动态 1
        Column() {
          Row() {
            this.AvatarImg($r('app.media.avatar_me'), 32)
            Column() {
              Text('枝间用户').fontSize(14).fontWeight(FontWeight.Medium)
                .fontColor(this.tc('#111111'))
              Text('#读书笔记').fontSize(11).fontColor(this.accentInk()).margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .margin({ left: 8 })
            Blank()
            Text('3小时前').fontSize(11).fontColor(this.tc('#999999'))
          }
          .width('100%')

          Text('今天读完《置身事内》第三章，最大的感受是：理解地方政府的行为逻辑，才能看懂很多经济现象背后的激励结构。')
            .fontSize(14).lineHeight(21).margin({ top: 8 }).width('100%')
            .fontColor(this.tc('#111111'))

          Stack() {
            if (!(this.previewOpen && this.previewKey === 'me_reading')) {
              Image($r('app.media.post_reading'))
                .width('100%')
                .height('100%')
                .objectFit(ImageFit.Cover)
                .borderRadius(10)
                .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                .onClick((event: ClickEvent) => {
                  this.openFromThumb($r('app.media.post_reading'), 'me_reading', event);
                })
            }
          }
          .width('100%')
          .height(160)
          .margin({ top: 8 })

          Row() {
            Row({ space: 5 }) {
              this.LineIcon(this.me1Liked ? 'heart_fill' : 'heart', 19, this.me1Liked ? this.tc('#E5484D') : this.tc('#888888'))
              Text(String(this.me1Likes))
                .fontSize(12)
                .fontColor(this.me1Liked ? this.tc('#E5484D') : this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            .onClick(() => {
              this.me1Liked = !this.me1Liked;
              this.me1Likes = this.me1Likes + (this.me1Liked ? 1 : -1);
            })
            Row({ space: 5 }) {
              this.LineIcon('comment', 19, this.tc('#888888'))
              Text('3').fontSize(12).fontColor(this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            Row({ space: 5 }) {
              this.LineIcon('repost', 19, this.tc('#888888'))
              Text('1').fontSize(12).fontColor(this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .margin({ top: 10 })
        }
        .width('100%')
        .padding(12)
        .backgroundColor(this.cardBg())
        .backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
        .border({ width: 1.5, color: this.cardBorder() })
        .borderRadius(16)
        .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
        .alignItems(HorizontalAlign.Start)
        .margin({ bottom: 10 })
        .onClick(() => {
          this.detailOpen = true;
        })

        // 我的动态 2
        Column() {
          Row() {
            this.AvatarImg($r('app.media.avatar_me'), 32)
            Column() {
              Text('枝间用户').fontSize(14).fontWeight(FontWeight.Medium)
                .fontColor(this.tc('#111111'))
              Text('#随手记').fontSize(11).fontColor(this.accentInk()).margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .margin({ left: 8 })
            Blank()
            Text('昨天').fontSize(11).fontColor(this.tc('#999999'))
          }
          .width('100%')

          Text('新做的鸿蒙客户端界面，玻璃质感加上悬浮底栏，切换动画也丝滑了不少。')
            .fontSize(14).lineHeight(21).margin({ top: 8 }).width('100%')
            .fontColor(this.tc('#111111'))

          Flex({ wrap: FlexWrap.Wrap }) {
            Stack() {
              if (!(this.previewOpen && this.previewKey === 'me_post2_img1')) {
                Image($r('app.media.design_detail')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(8)
                  .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                  .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.design_detail'), 'me_post2_img1', event); })
              }
            }
            .width(84).height(84).margin(4)
            Stack() {
              if (!(this.previewOpen && this.previewKey === 'me_post2_img2')) {
                Image($r('app.media.design_ui_2')).width('100%').height('100%').objectFit(ImageFit.Cover).borderRadius(8)
                  .onTouch((event: TouchEvent) => { event.stopPropagation(); })
                  .onClick((event: ClickEvent) => { this.openFromThumb($r('app.media.design_ui_2'), 'me_post2_img2', event); })
              }
            }
            .width(84).height(84).margin(4)
          }
          .margin({ top: 6 })

          Row() {
            Row({ space: 5 }) {
              this.LineIcon(this.me2Liked ? 'heart_fill' : 'heart', 19, this.me2Liked ? this.tc('#E5484D') : this.tc('#888888'))
              Text(String(this.me2Likes))
                .fontSize(12)
                .fontColor(this.me2Liked ? this.tc('#E5484D') : this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            .onClick(() => {
              this.me2Liked = !this.me2Liked;
              this.me2Likes = this.me2Likes + (this.me2Liked ? 1 : -1);
            })
            Row({ space: 5 }) {
              this.LineIcon('comment', 19, this.tc('#888888'))
              Text('6').fontSize(12).fontColor(this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
            Row({ space: 5 }) {
              this.LineIcon('repost', 19, this.tc('#888888'))
              Text('2').fontSize(12).fontColor(this.tc('#888888'))
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .margin({ top: 10 })
        }
        .width('100%')
        .padding(12)
        .backgroundColor(this.cardBg())
        .backgroundBlurStyle(this.cardBlur())
        .linearGradient({ angle: 165, colors: this.darkNow() ? [['#803C3C40', 0.0], ['#4D26262A', 0.5], ['#33161618', 1.0]] : [['#CCFFFFFF', 0.0], ['#66FFFFFF', 0.5], ['#40E3EAF5', 1.0]] })
        .border({ width: 1.5, color: this.cardBorder() })
        .borderRadius(16)
        .shadow({ radius: 20, color: this.cardShadow(), offsetY: 7 })
        .alignItems(HorizontalAlign.Start)
        .margin({ bottom: 10 })
        .onClick(() => {
          this.detailOpen = true;
        })

        Text('此页为界面预览（演示数据），不联网、不需要登录。正式功能请运行 pages/Index。')
          .fontSize(11).fontColor(this.tc('#AAAAAA')).margin({ top: 16 }).width('100%')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 100 })
    }
    .width('100%')
    .height('100%')
    .transition(this.tabTransition())
  }

  private areaNumber(value: Length): number {
    if (typeof value === 'number') {
      return value as number;
    }
    if (typeof value === 'string') {
      return parseFloat(value as string);
    }
    return 0;
  }

  private saveThumbRect(key: string, area: Area | undefined): void {
    if (area === undefined) {
      return;
    }
    const w: number = this.areaNumber(area.width);
    const h: number = this.areaNumber(area.height);
    const px: Length | undefined = area.globalPosition.x;
    const py: Length | undefined = area.globalPosition.y;
    if (w > 1 && h > 1 && px !== undefined && py !== undefined) {
      const x: number = this.areaNumber(px) - this.pageOriginX;
      const y: number = this.areaNumber(py) - this.pageOriginY;
      this.thumbRects.set(key, [x, y, w, h]);
    }
  }

  // 点击缩略图时直接从点击事件里取缩略图在页面中的位置（滚动后也是最新位置）
  private openFromThumb(src: ResourceStr, key: string, event: ClickEvent): void {
    const target: EventTarget = event.target;
    if (target !== undefined && target.area !== undefined) {
      this.saveThumbRect(key, target.area);
    }
    this.openPreview(src, key);
  }

  // [scale, posX, posY]：全屏大图缩回缩略图位置时的缩放与左上角偏移
  private targetTransform(key: string): number[] {
    const w: number = this.pageWidth > 0 ? this.pageWidth : 360;
    const h: number = this.pageHeight > 0 ? this.pageHeight : 800;
    const rect: number[] | undefined = this.thumbRects.get(key);
    if (rect === undefined || rect.length !== 4 || rect[2] <= 1) {
      return [0.28, 0, 0];
    }
    let s: number = rect[2] / w;
    if (s < 0.05) {
      s = 0.05;
    }
    if (s > 1) {
      s = 1;
    }
    const cx: number = rect[0] + rect[2] / 2;
    const cy: number = rect[1] + rect[3] / 2;
    return [s, cx - w / 2, cy - h / 2];
  }

  private openPreview(src: ResourceStr, key: string): void {
    const t: number[] = this.targetTransform(key);
    this.previewSrc = src;
    this.previewKey = key;
    this.previewClosing = false;
    this.previewScale = t[0];
    this.previewTx = 0;
    this.previewTy = 0;
    this.viewerX = t[1];
    this.viewerY = t[2];
    this.backdropAlpha = 0;
    this.previewOpen = true;
    // 先让大图在缩略图位置渲染一帧，再动画放大到全屏；期间缩略图隐藏，不会出现原图/缩略图重叠
    setTimeout(() => {
      if (!this.previewOpen || this.previewClosing) {
        return;
      }
      this.getUIContext().animateTo({ duration: this.animEnabled ? 180 : 0, curve: Curve.FastOutSlowIn }, () => {
        this.backdropAlpha = 1;
        this.previewScale = 1;
        this.viewerX = 0;
        this.viewerY = 0;
      });
    }, 30);
  }

  private closePreview(): void {
    if (!this.previewOpen || this.previewClosing) {
      return;
    }
    this.previewClosing = true;
    const t: number[] = this.targetTransform(this.previewKey);
    this.previewTx = 0;
    this.previewTy = 0;
    this.getUIContext().animateTo({
      duration: this.animEnabled ? 180 : 0,
      curve: Curve.FastOutSlowIn,
      onFinish: () => {
        this.previewOpen = false;
        this.previewClosing = false;
        this.previewScale = 1;
        this.viewerX = 0;
        this.viewerY = 0;
        this.previewTx = 0;
        this.previewTy = 0;
        this.backdropAlpha = 0;
      }
    }, () => {
      this.backdropAlpha = 0;
      this.previewScale = t[0];
      this.viewerX = t[1];
      this.viewerY = t[2];
    });
  }

  @Builder
  ImageViewer() {
    Stack() {
      // 黑色遮罩：透明度随开关或转场动画渐变
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#000000')
        .opacity(this.backdropAlpha)
        .onClick(() => {
          this.closePreview();
        })
      // 唯一显示的大图：打开时先摆在缩略图位置再放大到全屏；关闭时缩回缩略图位置后才恢复缩略图
      Image(this.previewSrc)
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Contain)
        .position({ x: this.viewerX, y: this.viewerY })
        .scale({ x: this.previewScale, y: this.previewScale })
        .translate({ x: this.previewTx, y: this.previewTy })
        .gesture(
          GestureGroup(GestureMode.Parallel,
            PinchGesture({ fingers: 2 })
              .onActionStart(() => {
                this.previewScaleStart = this.previewScale;
              })
              .onActionUpdate((event: GestureEvent) => {
                let s: number = this.previewScaleStart * event.scale;
                if (s < 1) { s = 1; }
                if (s > 4) { s = 4; }
                this.previewScale = s;
                if (s <= 1.001) {
                  this.previewTx = 0;
                  this.previewTy = 0;
                }
              }),
            PanGesture({ fingers: 1 })
              .onActionStart(() => {
                this.previewTxStart = this.previewTx;
                this.previewTyStart = this.previewTy;
              })
              .onActionUpdate((event: GestureEvent) => {
                if (this.previewScale > 1.001) {
                  this.previewTx = this.previewTxStart + event.offsetX;
                  this.previewTy = this.previewTyStart + event.offsetY;
                }
              })
          )
        )
        .onClick(() => {
          if (this.previewScale <= 1.01) {
            this.closePreview();
          }
        })
      // 关闭按钮
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.xmark')).fontSize(16).fontColor([Color.White])
      }.width(36).height(36).padding(0).accessibilityText('关闭图片')
        .backgroundColor('#66000000')
        .borderRadius(18)
        .position({ right: 18, top: 48 })
        .opacity(this.backdropAlpha)
        .onClick(() => {
          this.closePreview();
        })
      // 操作提示
      Text(this.previewScale > 1.01 ? Math.round(this.previewScale * 100) + '% · 拖动查看 · 点右上角关闭' : '双指缩放 · 点图片或空白处关闭')
        .fontSize(12)
        .fontColor('#D9FFFFFF')
        .width('100%')
        .textAlign(TextAlign.Center)
        .position({ left: 0, bottom: 36 })
        .opacity(this.backdropAlpha)
    }
    .width('100%')
    .height('100%')
  }
}
