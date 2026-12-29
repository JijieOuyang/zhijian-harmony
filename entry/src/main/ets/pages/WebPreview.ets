import { uiMaterial } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { common } from '@kit.AbilityKit';
import { addressHost, isWebAddress, PROJECT_ADDRESS } from '../util/WebLinks';

@Component
export struct WebPreview {
  initial: string = '';
  dark: boolean = false;
  surfaceColor: string = '#FFFFFF';
  material: uiMaterial.ImmersiveMaterial | undefined = undefined;
  toolbarBlur: BlurStyle = BlurStyle.COMPONENT_ULTRA_THICK;
  onBack: () => void = () => {};
  onClose: () => void = () => {};
  onCopy: (address: string) => void = () => {};
  onReady: (controller: webview.WebviewController) => void = () => {};
  private controller: webview.WebviewController = new webview.WebviewController();
  @State current: string = '';
  @State heading: string = '';
  @State progress: number = 0;
  @State failed: boolean = false;
  @State projectRestricted: boolean = false;

  aboutToAppear(): void {
    this.current = this.initial;
    this.onReady(this.controller);
  }

  private reload(): void {
    try {
      const retry = this.failed || this.projectRestricted;
      this.projectRestricted = false;
      this.failed = false;
      this.progress = 0;
      if (retry) { this.controller.loadUrl(this.current); }
      else { this.controller.refresh(); }
    } catch (_) { this.failed = true; }
  }

  private async external(): Promise<void> {
    if (!isWebAddress(this.current)) { return; }
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await ctx.openLink(this.current, { appLinkingOnly: false });
    } catch (_) {
      try { this.getUIContext().getPromptAction().showToast({ message: '无法打开，可复制链接后重试' }); } catch (_) {}
    }
  }

  @Builder
  Tool(icon: Resource, label: string, action: () => void) {
    Button({ type: ButtonType.Circle }) {
      SymbolGlyph(icon).fontSize(20).fontColor([this.dark ? '#F2F3F4' : '#202124'])
    }.width(40).height(40).backgroundColor(Color.Transparent).accessibilityText(label).onClick(() => { action(); })
  }

  @Builder
  Actions() {
    Menu() {
      MenuItem({ content: '复制链接' }).onClick(() => { this.onCopy(this.current); })
      MenuItem({ content: '在浏览器中打开' }).onClick(() => { this.external(); })
    }
  }

  build() {
    Column() {
      Row() {
        this.Tool($r('sys.symbol.chevron_left'), '返回', () => { this.onBack(); })
        this.Tool($r('sys.symbol.xmark'), '关闭网页', () => { this.onClose(); })
        Column({ space: 2 }) {
          Text(this.projectRestricted ? '枝间 · GitHub' : (this.failed ? '网页加载失败' : (this.heading || '网页预览')))
            .fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.dark ? '#FFFFFF' : '#191C20')
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(addressHost(this.current)).fontSize(11).fontColor(this.dark ? '#B4B9C0' : '#646B73')
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }.layoutWeight(1).padding({ left: 4, right: 4 })
        this.Tool($r('sys.symbol.arrow_2_circlepath'), '刷新网页', () => { this.reload(); })
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.ellipsis_circle')).fontSize(20).fontColor([this.dark ? '#F2F3F4' : '#202124'])
        }.width(40).height(40).backgroundColor(Color.Transparent).accessibilityText('网页操作')
          .bindMenu(this.Actions())
      }.width('100%').height(52).padding({ left: 6, right: 6 })
        .backgroundColor(this.material ? Color.Transparent : this.surfaceColor)
        .backgroundBlurStyle(this.toolbarBlur).systemMaterial(this.material)
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
        .width('100%').height(2).color('#287AF4').backgroundColor(Color.Transparent)
        .visibility(!this.failed && this.progress < 100 ? Visibility.Visible : Visibility.Hidden)
      Stack() {
        Web({ src: this.initial, controller: this.controller, incognitoMode: true })
          .width('100%').height('100%')
          .fileAccess(false).geolocationAccess(false).mixedMode(MixedMode.None)
          .javaScriptAccess(true).domStorageAccess(true).multiWindowAccess(false)
          .onOverrideUrlLoading((request: WebResourceRequest) => !isWebAddress(request.getRequestUrl()))
          .onLoadIntercept((event: OnLoadInterceptEvent) => !isWebAddress(event.data.getRequestUrl()))
          .onPageBegin((event: OnPageBeginEvent) => {
            if (!isWebAddress(event.url)) { return; }
            if (event.url !== PROJECT_ADDRESS) { this.projectRestricted = false; }
            this.current = event.url;
            this.heading = '';
            this.failed = false;
          })
          .onPageEnd((event: OnPageEndEvent) => {
            if (isWebAddress(event.url)) { this.current = event.url; }
            this.progress = 100;
          })
          .onProgressChange((event: OnProgressChangeEvent) => { this.progress = event.newProgress; })
          .onTitleReceive((event: OnTitleReceiveEvent) => {
            this.heading = event.title;
            // 部分内核在页面开始前即发送 HTTP 错误，GitHub 的错误页标题也可用于确认。
            if (this.current === PROJECT_ADDRESS && /^Page not found/i.test(event.title)) {
              this.projectRestricted = true;
            }
          })
          .onErrorReceive((event: OnErrorReceiveEvent) => {
            if (event.request.isMainFrame() && event.error.getErrorCode() !== -3) { this.failed = true; }
          })
          .onHttpErrorReceive((event: OnHttpErrorReceiveEvent) => {
            if (event.request.isMainFrame() && event.request.getRequestUrl() === PROJECT_ADDRESS &&
              event.response.getResponseCode() === 404) { this.projectRestricted = true; }
          })
          .onRenderExited(() => { this.failed = true; })
          .visibility(this.failed || this.projectRestricted ? Visibility.Hidden : Visibility.Visible)
        if (this.failed || this.projectRestricted) {
          Column({ space: 16 }) {
            if (this.projectRestricted) {
              Text('此仓库需要访问权限').fontSize(18).fontWeight(FontWeight.Medium)
                .fontColor(this.dark ? '#FFFFFF' : '#16181C')
              Text('请在浏览器中登录有权访问该仓库的 GitHub 账号。')
                .fontSize(14).lineHeight(21).width('75%').textAlign(TextAlign.Center)
                .fontColor(this.dark ? '#BEC3CA' : '#616974')
              Button('在浏览器中打开').onClick(() => { this.external(); })
            } else {
              Text('暂时无法加载网页').fontSize(17).fontColor(this.dark ? '#FFFFFF' : '#16181C')
              Button('重新加载').onClick(() => { this.reload(); })
            }
            Button('复制链接').backgroundColor(Color.Transparent).fontColor(this.dark ? '#82B7FF' : '#1261CA')
              .onClick(() => { this.onCopy(this.current); })
          }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            .backgroundColor(this.surfaceColor)
        }
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').backgroundColor(this.surfaceColor)
  }
}
