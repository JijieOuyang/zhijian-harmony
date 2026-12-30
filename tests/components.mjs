import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const read = file => readFileSync(file, 'utf8');
const root = 'entry/src/main/ets';
const pages = readdirSync(join(root, 'pages')).filter(name => name.endsWith('.ets'));
const main = read(join(root, 'pages/Index.ets'));
const preview = read(join(root, 'pages/Preview.ets'));
const web = read(join(root, 'pages/WebPreview.ets'));

test('组件来源：应用与入口模块不引入外部依赖，ArkTS 只导入本地模块和系统 Kit', () => {
  for (const file of ['oh-package.json5', 'entry/oh-package.json5']) {
    assert.deepEqual(JSON.parse(read(file)).dependencies, {});
  }
  for (const path of readdirSync(root, { recursive: true }).filter(f => f.endsWith('.ets'))) {
    for (const [, specifier] of read(join(root, path)).matchAll(/\bfrom\s+['"]([^'"]+)['"]/g)) {
      assert.match(specifier, /^(?:@kit\.|\.\.?\/)/, path + ': ' + specifier);
    }
  }
});

test('图标：扫描各页面的系统符号，安装 SDK 时逐项比对系统资源表', t => {
  const symbols = new Set();
  for (const file of pages) {
    const contents = read(join(root, 'pages', file));
    assert.doesNotMatch(contents, /sys\.symbol\.more['"]|Text\(['"][←→×✕⚙＋♡♥]['"]\)/);
    for (const [, name] of contents.matchAll(/sys\.symbol\.(\w+)/g)) symbols.add(name);
  }
  for (const name of ['bookmark', 'bookmark_fill', 'gearshape', 'chevron_left', 'ellipsis_circle']) {
    assert.ok(symbols.has(name), name);
  }
  if (!process.env.ZHIJIAN_SDK_RESOURCES) return t.diagnostic('未指定 SDK 系统资源表，已检查关键图标引用');
  const registry = read(process.env.ZHIJIAN_SDK_RESOURCES);
  for (const name of symbols) assert.match(registry, new RegExp('\\b' + name + ':\\s*\\d+'));
  t.diagnostic('已核对系统图标数 ' + symbols.size);
});

test('材质：正式页和演示页仅使用清透、光感和薄模糊',()=>{
  for(const source of [main, preview]){
    assert.doesNotMatch(source,/glassLevel|glass_intensity_v2|玻璃强度|ImmersiveStyle\.(REGULAR|ULTRA_THICK)/);
    assert.match(source,/ImmersiveStyle\.ULTRA_THIN/);
    assert.match(source,/BlurStyle\.COMPONENT_THIN/);
    assert.match(source,/interactive: true,\s*lightEffect: \{ color: Color\.White \}/);
    assert.match(source,/uiMaterial\.isImmersiveMaterialSupported\(\)/);
  }
});

test('控制项：登录和外观使用胶囊按钮，网页工具栏跟随主界面材质和背景', () => {
  for (const label of ['扫码登录','手机号登录','跟随系统','浅色','深色']) {
    assert.ok(main.includes("Button('" + label + "', { type: ButtonType.Capsule })"), label);
  }
  assert.match(main, /surfaceColor: this\.pageBg\(\)/);
  assert.match(web, /backgroundBlurStyle\(this\.toolbarBlur\)\.systemMaterial\(this\.material\)/);
  assert.match(web, /Web\(\{ src: this.initial, controller: this.controller, incognitoMode: true \}\)/);
});
