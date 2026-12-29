// 真实页面与本地预览共用同一套配色。每组分别提供浅色、深色下的前景和浅底色。
export interface BranchPalette {
  key: string;
  label: string;
  light: string;
  dark: string;
  softLight: string;
  softDark: string;
}

export const PALETTES: BranchPalette[] = [
  { key: 'forest', label: '森林绿', light: '#146B58', dark: '#ADE4CB', softLight: '#E1F4EA', softDark: '#193C32' },
  { key: 'yellow', label: '活力黄', light: '#FFD60A', dark: '#48484A', softLight: '#FFF4CC', softDark: '#3A3320' }
];

export function paletteFor(key: string): BranchPalette {
  return key === 'yellow' ? PALETTES[1] : PALETTES[0];
}

@Component
export struct AccentPicker {
  @Prop current: string = 'forest';
  @Prop dark: boolean = false;
  onPick: (key: string) => void = () => {};

  build() {
    Row({ space: 6 }) {
      ForEach(PALETTES, (p: BranchPalette) => {
        Button({ type: ButtonType.Normal }) {
          Column({ space: 6 }) {
            Stack() {
              Circle().width(24).height(24).fill(p.key === 'yellow' ? p.light : (this.dark ? p.dark : p.light))
              if (this.current === p.key) {
                SymbolGlyph($r('sys.symbol.checkmark')).fontSize(14)
                  .fontWeight(FontWeight.Bold).fontColor([p.key === 'yellow' ? '#111111' : (this.dark ? '#142320' : '#FFFFFF')])
              }
            }
            Text(p.label).fontSize(12).maxLines(1)
              .fontColor(this.dark ? '#F2F4F3' : '#111111')
              .fontWeight(this.current === p.key ? FontWeight.Bold : FontWeight.Normal)
          }
        }.padding(0)
        .layoutWeight(1).height(66).borderRadius(14)
        .backgroundColor(this.current === p.key ? (this.dark ? p.softDark : p.softLight) : Color.Transparent)
        .accessibilityGroup(true)
        .accessibilityText(p.label + (this.current === p.key ? '，已选中' : ''))
        .onClick(() => { this.onPick(p.key); })
      }, (p: BranchPalette) => p.key)
    }
    .width('100%').margin({ top: 12 })
  }
}

// 两只小鸟独立跳动。使用组件自身的动画生命周期，空列表和关闭动画时静止。
@Component
export struct BranchBirds {
  @Prop yellow: boolean = false;
  @Prop @Watch('syncMotion') moving: boolean = false;
  private syncMotion(): void {
    this.raised = this.moving;
  }
  @Prop dark: boolean = false;
  @State private raised: boolean = false;

  @Builder
  Bird(color: string, flip: boolean) {
    Stack() {
      Ellipse().width(33).height(28).fill(color).rotate({ angle: -22 })
      Ellipse().width(14).height(6).fill(color).rotate({ angle: -30 }).translate({ x: -14, y: 10 })
      Rect().width(7).height(7).radius(1).fill(color).rotate({ angle: 45 }).translate({ x: 14, y: -5 })
      Circle().width(4).height(4).fill(this.dark || this.yellow ? '#142320' : '#FFFFFF').translate({ x: 6, y: -7 })
    }
    .width(38).height(32)
    .scale({ x: flip ? -0.86 : 1, y: flip ? 0.86 : 1 })
    .translate({ y: (flip ? 2 : 0) + (this.raised ? -5 : 0) })
    .animation({ duration: this.moving ? 480 : 0, delay: this.moving && flip ? 160 : 0, curve: Curve.EaseInOut,
      iterations: this.moving ? -1 : 1, playMode: PlayMode.Alternate })
  }

  build() {
    Column() {
      Circle().width(6).height(6).fill('#FF805F').translate({ x: 3, y: 2 })
      Row({ space: 2 }) {
        this.Bird(this.yellow ? '#FF9F0A' : (this.dark ? '#D5F4E6' : '#146B58'), false)
        this.Bird(this.yellow ? '#FFD60A' : (this.dark ? '#80C9AD' : '#5CA98B'), true)
      }
      Row().width(80).height(4).borderRadius(2).backgroundColor(this.yellow ? '#A38B49' : (this.dark ? '#88AB9E' : '#92BDAE'))
    }
    .padding({ top: 8, bottom: 12 }).accessibilityLevel('no')
    .onAppear(() => { this.raised = this.moving; })
  }
}
