# jikémon（JikeHarmony）

即刻（Jike）的 **非官方 HarmonyOS NEXT 第三方客户端**，纯 ArkTS / ArkUI 编写。

> 版本更新日志：[CHANGELOG.md](CHANGELOG.md) · [GitHub Releases](https://github.com/jiaxuanrushi/jikemon/releases)

> ⚠️ 本项目是个人学习研究项目，与即刻官方（上海若友网络科技有限公司）无任何关系。
> 接口来自网页版的公开逆向成果（`api.ruguoapp.com`），随时可能随官方改动失效；
> 请勿将本应用公开分发、上架应用商店或用于商业用途，由此产生的账号、法律风险由使用者自行承担。

---

## 更新日志 · v1.1.0

- **关注页**：删除顶部「关注」标题；好友状态玻璃条居中显示（内容较少时整条居中，超过一屏可横向滑动），底部悬浮导航栏保持不变。
- **状态（Story）**
  - 点击好友头像时，整块头部玻璃面板通过 `geometryTransition` 从原位放大为状态界面，返回时缩回原位；不再只放大单个头像。
  - 展开后的面板沿用头部同款 `backgroundEffect` 模糊强度、玻璃渐变与描边；顶部保留全部好友头像，可随时点击切换查看不同好友的状态。
  - 状态内支持分段进度条、左右点击切换上下条、5 秒自动切换；底部支持点赞 / 取消点赞（`/1.0/stories/like`、`/unlike`）与查看真实评论（`/1.0/comments/list`，`targetType=STORY`），并显示浏览数；「赞过的人」面板显示点赞总数，因官方接口 `likedUsers` 始终为空数组，会明确提示暂不提供点赞用户名单。
- **发现页**：删除「动态广场 · 随机逛逛圈子」副标题；「换一批」改为圆形线条刷新图标按钮，使用与底部导航栏一致的模糊度、玻璃渐变、描边和阴影。
- **我 · 主页访客**：新增「主页访客」卡片与独立访客页，读取个人资料 `profileVisitInfo` 的今日访客数与最近访客；最近访客可点击进入主页；每次打开「我」或访客页时把最新访客记录保存在本机（最多 30 位）；页面内说明官方接口仅返回今日计数与最近一位访客。

## 更新日志 · v1.0.0

按体验评审完成的第一轮打磨（对应评审 P0–P4）：

- **P0 基础体验**
  - 深色模式：补齐提醒流文字颜色映射（#444444 等），通知正文、引用文字在纯黑背景下清晰可读；动态卡片改为纯色背景 + 轻圆角 + 极弱分隔，去除深色下的灰色描边。
  - 通知：四分类「评论与回复 / 赞和收藏 / @我的 / 新增关注」；点击通知下方原动态卡片可直接进入动态详情，返回保留通知页与原位置。
  - 图片布局：ImageGrid 重写，1 张按原图比例展示（限制最大高度）、2 张等宽双列、3/4 张等宽网格、5 张上三下二、6–9 张九宫格；加载中显示底色占位，减少大片空白。
  - 多图预览：支持左右滑动切换、顶部序号 
 / total、双击放大、下滑关闭、长按保存到相册。
- **P1 社交功能**
  - 点击头像 / 昵称进入**用户主页**（资料、关注 / 粉丝 / 动态数、关注与取消关注、TA 的动态分页加载）；点击规则与正文进入详情、话题进入圈子、图片进入预览区分。
  - **关注列表 / 粉丝列表**（我的与 TA 的均可点开，支持分页与进入对方主页）。
  - **搜索**：发现页顶部新增搜索入口，支持动态、用户、圈子搜索，用户与圈子结果可点击进入。
  - 评论加载失败与「还没有评论」区分提示，点击评论可回复该条评论（
eplyToCommentId）。
- **P2 发布功能**
  - 发布页移除手填圈子 ID，改为**圈子选择器**（最近使用、搜索圈子、不添加到圈子）；支持选择最多 9 张图片并上传；草稿自动保存（文字 + 所选圈子），取消时继续保留二次确认。
  - 发布页改为顶部取消 / 发布、中间大面积输入区、图片区、圈子行与底部提示。
- **P3 视觉重构**
  - 精简玻璃：仅底部悬浮导航栏与顶部悬浮栏保留毛玻璃，动态卡片 / 评论 / 设置改为纯色分组卡片 + 弱阴影。
  - 关注页合并「关注」标题与好友状态为一条 92% 玻璃条，去掉「看看即友们的新鲜事」；向上滚动自动收起、向下滚动重新展开。
  - 统一字号：页面标题 26、昵称 15 加粗、正文 16 / 行高 24、圈子 13、时间 12、底栏文字 12。
- **P4 性能优化**
  - 个人主页动态改为**首屏 20 条 + 触底分页 + 本地缓存**（jike_compose preferences 的 my_posts_cache），动态总数优先使用资料统计值，避免启动时连续拉取几十页。
  - 页面栈统一为 screenStack 叠层管理（main → topic / search / user / userList / detail），返回逐层弹出并保留来源页与滚动位置。

**已知限制（受公开接口所限暂未实现）**：收藏、赞过的动态、我的评论列表暂无可用网页端接口；Index.ets 仍为单文件，组件拆分留待后续版本；通知跳转进入动态详情后暂未自动定位到对应评论。

---
## 一、这个项目是什么

- 平台：HarmonyOS 26.0.0 及以上（API 26 起，Stage 模型；`compatibleSdkVersion` / `targetSdkVersion` 为 `26.0.0`，这样官方沉浸光感材质不会触发 API 兼容性警告。如需兼容旧设备，可把两者改回 `5.0.0(12)`，功能会自动走玻璃 fallback，但会重新出现 API 26 兼容性提示）
- 语言：ArkTS + ArkUI（无任何第三方 ohpm 依赖）
- 用途：在鸿蒙设备上登录即刻、刷关注流、逛「发现」（动态广场随机板块/随机内容）、按话题浏览最新动态、看详情/评论、点赞、评论、发动态、看关注人状态（Story）并发布自己的状态、看通知
- 登录方式：**扫码登录**（用即刻 App 扫一扫确认）或**手机号 + 短信验证码登录**（+86，与即刻 App 同接口），不需要抓包

## 二、已实现的功能

| 模块 | 功能 | 对应接口 |
| --- | --- | --- |
| 登录 | 扫码登录（生成二维码、轮询确认）与手机号验证码登录（发送验证码 60s 倒计时、登录后保存 token）、401 自动刷新 | `POST /sessions.create`、`GET /sessions.wait_for_confirmation`、`POST /1.0/users/getSmsCode`、`POST /1.0/users/mixLoginWithPhone`、`POST /app_auth_tokens.refresh` |
| 状态（Story） | 关注页顶部居中显示**关注人状态玻璃条**：圆形头像 + 下方 ID（「我的状态」入口带头像与黄色加号），关注的人按最近更新时间倒序排列；同一用户多条状态时在头像后方叠出两层彩色圆环呈现**堆叠状态**；点击头像时整块头部玻璃面板用官方 `geometryTransition` 原位放大为状态界面（模糊度沿用头部玻璃），返回时缩回原位；顶部保留全部好友头像可随时切换；同一用户多条按最新在前显示分段进度条，5 秒自动切换、点左右半屏切换，点 ✕ 或系统返回收回原位；自动调 `/1.0/stories/read` 标记已读；自己的「我的状态」打开系统图库选图，预览页可填 140 字文字，发布时取七牛上传凭证 → multipart 直传七牛 → 调 `stories/add` 发布 | `GET /1.0/stories/followingFeed`、`GET /1.0/stories/listUserStories?username=`、`POST /1.0/stories/read`、`POST /1.0/stories/add`、`GET https://upload.ruguoapp.com/token?bucket=jike&uploadType=PIC`、`POST https://upload.qiniup.com` |
| 关注 | 关注动态流、上滑加载更多；**页面内刷新按钮已移除**，单击底栏「关注」返回顶部并刷新首页（刷新/加载更多失败保留已有内容并提示，分页按 id 去重） | `POST /1.0/personalUpdate/followingUpdates` |
| 详情 | 单条动态详情；顶部只保留独立圆形返回玻璃块（已移除「动态详情」标题板块）；以覆盖层打开并保活主界面，返回时回到来源 Tab 与原滚动位置；写评论输入框与发送按钮固定在最下方并适配键盘缩放（`KeyboardAvoidMode.RESIZE`），评论区紧跟动态卡片，Scroll 顶对齐避免短内容中部留白；转发图标可点开转发二级界面 | `GET /1.0/originalPosts/get?id=` |
| 话题 | 动态卡片、详情页中的 `#话题` 以及「发现」页随机话题 chips 都可点击进入话题页；独立圆形返回按钮 + 话题名玻璃标题条 +「最新动态」；只看该话题最新的相关动态，上滑自动分页加载（按 `lastId` 续页、按 id 去重）；从关注/发现进入话题返回原列表，从话题点开动态返回话题，从动态点话题再返回详情 | `POST /1.0/topics/tabs/square/feed` |
| 互动 | 点赞 / 取消点赞：卡片与详情页都用线条心形图标 + 数量，点后图标和数字变红；**乐观更新 + 单条互斥**，失败只回滚点赞字段并同步关注流/发现/话题/搜索/我的动态/详情；评论、转发也用线条图标 | `POST /1.0/originalPosts/like`、`/unlike` |
| 转发 | 转发二级界面：关注流卡片与详情页的转发图标可点击，全屏覆盖层从底部滑入并保留来源页面；**已移除顶部标题/返回板块**，原动态内容预览放在最上方，配文输入框紧挨着放在原内容下方（可不填，2000 字计数），底部只保留「取消 / 转发」两个按钮（取消/系统返回如有草稿弹窗确认；键盘弹起时页面缩放、按钮停在键盘上方）；发送调用 `POST /1.0/reposts/add`（body：`{ content, syncComment: false, targetId, targetType }`，转发动态时 `targetType=REPOST`），成功后本地转发数 +1 并同步各列表/详情 | `POST /1.0/reposts/add` |
| 评论 | 评论列表（每条评论左侧显示评论者头像，接口无头像时回退首字母圆底）、加载更多（防重复、按 id 去重）、发评论（输入框回车发送并收起键盘）、**评论点赞/取消点赞**（按评论 id 乐观更新 + 单条互斥 + 失败回滚） | `POST /1.0/comments/listPrimary`、`POST /1.0/comments/add`、`POST /1.0/comments/like`、`POST /1.0/comments/unlike`（body：`{ targetType: "ORIGINAL_POST", id: commentId }`） |
| 发帖 | 发布文字动态（可选填圈子 ID 发到圈子）；入口是底栏中间的黄色圆形「＋」按钮；头部取消按钮为独立玻璃块、发布按钮独立胶囊，已去掉「发布动态」标题；表单可滚动适配键盘（键盘弹起页面自动缩放），带 2000 字计数，取消/系统返回时如有草稿会弹窗确认 | `POST /1.0/originalPosts/create` |
| 发现 | 底栏原「搜索」改为「发现」：调用动态广场推荐流，过滤掉公告类内容后由客户端随机洗牌，展示来自不同圈子/板块的随机内容；顶部展示随机话题 chips（可点进话题页），右上角「换一批」重新获取并洗牌，上滑分页加载；数据即时同步点赞状态 | `POST /1.0/recommendFeed/list` |
| 通知 | 消息页精简为「点赞」「提到你」两个分类切换：点赞归入赞了动态/评论；评论、回复、提到归入「提到你」；关注/打招呼等不再混入。去掉顶部「通知」标题和「刷新」按钮，消息改为扁平行 + 细横线分隔（无卡片/圆角板块）；**点赞消息下方展示被点赞动态的缩略图 + 部分文字**（`referenceItem.referenceImageUrl` 作缩略图，无图动态用黄色引号占位块 + 最多两行文字截断）；**评论 / 回复 / 提到等「提到你」消息也增加相关动态预览**（`referenceItem.content` 显示原动态正文，评论/提及类接口通常不返回缩略图，使用引号占位块，并在预览上方标「原动态」）；保留触发者头像/昵称、中文动作、评论内容、多用户「等 N 人」与上滑加载更多；切到通知 Tab 时静默刷新并保留已有数据直到新数据返回 | `POST /1.0/notifications/list`、`GET /1.0/notifications/unread` |
| 我的 | 查看本人资料（头像、昵称、@即刻号、简介、关注/粉丝/动态数）、**全部「我的动态」卡片**（自动翻页拉全 + `List + LazyForEach` 列表懒加载，上百条也不会一次渲染卡顿）；**置顶动态**（接口 `pinned.personalUpdate === true`）在卡片时间左侧显示黄色「置顶」小胶囊，详情页作者行同样显示；`usernameSet=false` 或 username 是 UUID/纯数字等原始 ID 时不展示原始号码，显示「即刻号暂未设置」 | `GET /1.0/users/profile?username=`、`POST /1.0/personalUpdate/single` |
| 设置 | 深浅色模式（跟随系统/浅色/深色）、玻璃强度（清透/标准/浓厚）、页面切换动画开关、重置默认设置、**退出登录**（带确认弹窗）、关于；入口在「我」页右上角，设置项用 `preferences('jike_settings')` 持久化，重启后仍生效 | 无（本地设置，`@kit.ArkData` preferences） |
| 图片预览 | 点击动态里的图片：从缩略图位置放大到全屏，退出缩回原位；双指缩放（1–4 倍）、放大后单指拖动、点图片/空白/✕ 关闭；**动画期间只渲染一张大图**，缩略图隐藏到关闭动画结束，避免原图/缩略图重叠 | `animateTo` + `position`/`scale` 手动变换（本地） |
| 视觉 | 官方「沉浸光感」玻璃材质 + 底栏官方 `backgroundEffect` 强模糊（按玻璃强度控制 radius 24/36/56、饱和度 1.9、低透明度玻璃色，底层图片变成模糊色块、文字不可读）；**关注页头部改为悬浮玻璃胶囊板块**（宽 36%、高 68vp、圆角 26vp、左边距 5%、上边距 10vp、靠左悬浮铺在首页内容之上），模糊/透明度与底栏共用 `bottomGlassEffect()` 和同款高光描边、渐变、投影，标题 24fp；列表顶部 86vp 透明占位，滚动时卡片从悬浮板块下方穿过并被模糊；头部 `HitTestMode.None` 不拦截列表手势；6–9 张图片一行 3 张网格、纯白/纯黑背景（无光斑）、详情官方 `geometryTransition` 共享元素一镜到底、话题页从右侧滑入、转发页从底部滑入、发现/话题样式与整体玻璃风一致、首页信息流全屏化并透过悬浮底栏显示、深色模式无浅色块、状态栏/导航栏随深浅色和全屏看图切换、页面与 Tab 切换动效；底栏中间是黄色圆形发布按钮（黑色加号） | `uiMaterial.ImmersiveMaterial` + `systemMaterial`（API 26）；底栏/悬浮头 `backgroundEffect`；卡片 `backgroundBlurStyle(this.cardBlur())`；详情 `geometryTransition` + `animateTo` |

`JikeApi` 里还预留了这些未接到界面上的方法，方便继续扩展：

- `getTopicFeed(topicId, limit, loadMoreKey)` —— 圈子动态（先试 `/1.0/topics/tabs/square/feed`，失败再试 `/1.0/topics/tabs/selected/feed`）
- `getUnreadCount()` —— 未读通知数

## 三、原理解释（接口怎么调通的）

Web 版即刻的接口不校验 App 抓包参数，只需要网页端的请求头即可：

```
Origin: https://web.okjike.com
Referer: https://web.okjike.com/
User-Agent: Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) ...
x-jike-access-token: <登录后拿到的 access token>
```

### 1. 扫码登录流程

1. `POST https://api.ruguoapp.com/sessions.create`，body 为 `{}` → 返回 `{"uuid": "..."}`。
2. 把下面这个字符串生成二维码（App 内用 `Web` 组件加载 `rawfile/qr.html`，内嵌 MIT 协议的 qrcode-generator 生成 SVG）：

   ```
   jike://page.jk/web?url=<encodeURIComponent("https://www.okjike.com/account/scan?uuid=" + uuid)>&displayHeader=false&displayFooter=false
   ```

3. 用即刻 App 的「扫一扫」扫描二维码 → 手机上点确认。
4. App 每 2 秒请求一次 `GET /sessions.wait_for_confirmation?uuid=<uuid>`：
   - `400`：还没确认（继续等）
   - `200`：确认成功，从响应头或响应体里取 `x-jike-access-token`、`x-jike-refresh-token`
   - `404` / `410`：二维码过期，重新生成
5. 之后每次请求带 `x-jike-access-token`。遇到 `401` 时：

   ```
   POST /app_auth_tokens.refresh
   headers: x-jike-refresh-token: <refresh token>
            x-jike-access-token: ""
   body: {}
   ```

   新 token 同样从响应头/体里取，并覆盖本地存储；然后重试原请求一次。

### 2. 请求与响应格式

- 所有业务接口都是 `POST` + JSON body（除了 `GET /1.0/originalPosts/get`、`GET /1.0/users/profile`、`GET /1.0/notifications/unread`）。
- 列表接口返回 `{ data: [...], loadMoreKey: {...} }`，把 `loadMoreKey` 原样放进下一次请求的 `loadMoreKey` 字段就能翻页。
- 发帖要发到圈子，字段名必须是 `submitToTopic`（传 `topicId`/`topicIds` 都无效，来自社区验证）。
- 点赞/评论目前固定为 `ORIGINAL_POST` 类型；转发类型（REPOST）的动态没有做单独的动作按钮。

### 3. 可能不稳定的接口

- `POST /1.0/comments/listPrimary`（评论列表）和 `POST /1.0/topics/tabs/*/feed`（圈子动态）来自移动端 SDK 的路径，
  没有像关注流那样被长期验证。如果评论加载不出来，界面会显示「还没有评论（或评论接口暂不可用）」，不影响其他功能。

## 四、工程结构

```
JikeHarmony/
├── AppScope/
│   ├── app.json5                    # 包名 com.example.jikeharmony（可自行修改）
│   └── resources/base/              # 应用名称、图标
├── build-profile.json5              # API 26（compatibleSdkVersion/targetSdkVersion = "26.0.0"），Stage 模型
├── hvigorfile.ts / hvigor/          # hvigor 构建配置
├── oh-package.json5
└── entry/
    ├── build-profile.json5 / hvigorfile.ts / oh-package.json5
    └── src/main/
        ├── module.json5             # 声明 INTERNET 权限
        ├── ets/
        │   ├── entryability/EntryAbility.ets
        │   ├── model/Models.ets     # 接口原始类型 + UI 模型
        │   ├── model/Normalize.ets  # 原始数据 → UI 模型的归一化
        │   ├── service/JikeApi.ets  # HTTP 客户端：扫码登录、token 刷新、全部接口
        │   ├── util/TimeUtil.ets    # 相对时间显示
        │   ├── pages/Index.ets      # 全部界面：登录/关注/发现/话题/通知/我/详情/发动态/设置/图片预览
        │   └── pages/Preview.ets    # 早期演示数据预览页（不联网，给 Previewer 用；最新功能以 Index.ets 为准）
        └── resources/
            ├── base/profile/main_pages.json
            └── rawfile/qr.html      # 内嵌 qrcode-generator（MIT）的二维码渲染页
```

## 五、编译、签名与预览

> 构建状态：已用 DevEco Studio 26.0.1 自带的 hvigor 6.26.22 命令行构建通过（`BUILD SUCCESSFUL`，0 个 ArkTS 警告），
> 生成未签名包 `entry/build/default/outputs/default/entry-default-unsigned.hap`（约 2368.9 KB，工程根目录已放一份
> `JikeHarmony-unsigned.hap` 副本；源码压缩包约 1154.9 KB）。已在 DevEco Studio 自带模拟器（API 26 / HarmonyOS 7.0.1，1280×2832）上通过 `hdc install -r` 实测：登录态保持、关注流刷新/滚动且卡片从悬浮玻璃头部和右侧状态条下方穿过并被模糊、悬浮头部右侧 Story 状态条（按最近更新时间排序 / 头像+ID / 我的状态入口 / 横向滚动）、点击头像以官方 `geometryTransition` + `animateTo` 展开全屏 Story（关注胶囊向左被挤开）、左右半屏切换/5 秒自动关闭/✕ 关闭回原位、系统图库选图入口、StoryComposeView 预览与取消、发现页随机板块/随机内容与「换一批」、话题页分页与返回、通知页「点赞/提到你」分类与点赞缩略图+文字预览及评论/提及的原动态预览、我的页置顶动态「置顶」胶囊标识、详情页无标题栏且评论框固定底部并随键盘上移、转发页无顶部板块（原动态在上、输入框紧挨其下、底部只有取消/转发）与草稿放弃确认、发动态独立取消块与取消/返回、图片缩放与系统返回、设置三档玻璃/深浅色持久化、退出登录确认弹窗、系统返回逐级回退；未签名 HAP 在该模拟器上可直接安装（真机仍需按下方步骤签名）。

### 1. 编译

1. 安装 **DevEco Studio 26.0.1 或更新版本**（自带 HarmonyOS SDK API 26；本项目在 DevEco Studio 26.0.1 / API 26 上构建通过）。
2. `File → Open` 选择 `JikeHarmony` 目录，等待 Sync 完成。
3. 命令行构建（已验证，未配置签名时会输出 unsigned HAP）：

```powershell
$env:DEVECO_SDK_HOME = "D:\DevEco Studio\sdk"
$env:JAVA_HOME = "D:\DevEco Studio\jbr"
$env:PATH = "D:\DevEco Studio\tools\node;D:\DevEco Studio\tools\ohpm\bin;D:\DevEco Studio\tools\hvigor\bin;$env:PATH"
cd JikeHarmony
hvigorw assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
```

### 2. 签名（安装到真机前必须做）

未签名的 HAP 在 HarmonyOS 5+ 上会被拒绝安装。最省事的是 DevEco Studio 的自动签名：

1. 手机打开开发者选项和 USB 调试，用数据线连电脑，手机上点「允许 USB 调试」；电脑上 `hdc list targets` 能看到设备（或使用 DevEco 的模拟器）。
2. DevEco Studio 中打开 `File → Project Structure → Signing Configs`（中文界面：文件 → 项目结构 → 签名配置）。
3. 勾选 `Automatically generate signature`（自动生成签名），点 `Sign In` 登录华为账号（需华为开发者账号）。
4. 等待自动生成证书和 Profile（会写入 `build-profile.json5` 的 `signingConfigs`，材料一般放在 `C:\Users\<用户名>\.ohos\config\`），点 OK。
5. 点 Run `entry`，或在 `Build → Build Hap(s)/APP(s) → Build Hap(s)` 后得到
   `entry/build/default/outputs/default/entry-default-signed.hap`，之后可用 `hdc install -r entry-default-signed.hap` 安装。

> 调试签名会绑定当前设备的 UDID，换设备要重新签。没有华为开发者账号时，也可以用第三方侧载/签名工具（如 Qmart 里的端侧签名工具），但不如自动签名稳妥。

### 3. 只想看界面：Previewer 预览（不用签名、不用手机）

项目里额外准备了一个**纯演示数据**的预览页 `entry/src/main/ets/pages/Preview.ets`（不联网、不需要登录）：

1. 在 DevEco Studio 左侧项目树中打开 `entry/src/main/ets/pages/Preview.ets`。
2. 点击编辑器右侧的「预览器 / Previewer」标签（没有的话：`View → Tool Windows → Previewer`）。
3. 等编译完成后即可看到界面：关注流（两张示例动态卡片已换成 AI 生成的头像和配图；底栏中间黄色圆形「＋」按钮打开发动态（顶部品牌栏已去掉））→ 点卡片进入「详情」示例（可点赞）→ 点图片可全屏放大（双指缩放/拖动/点空白或 ✕ 关闭）→ 底部 Tab 切换「搜索」「通知」「我」（注意：Preview.ets 是早期演示页，底栏仍显示旧「搜索」，最新「发现 / 话题 / 通知分类」以正式入口 Index.ets 为准）；「我」页资料下方带两条「我的动态」演示卡片，右上角「设置」可体验深浅色模式、玻璃强度三档、切换动画开关与「退出登录」（退出登录已从「我」页移到设置页，预览页点击只弹演示提示）；「发动态」可打开模拟发布页（可输入文字、点发布，演示用不会真的发送）。
4. 每个示例块都对应正式页面 `pages/Index.ets` 的样式，方便先看效果、再决定要不要签名跑真机。

> 说明：正式入口 `pages/Index` 启动时会先进入登录页，其二维码是本地 `Web` 组件；Previewer 对 Web 组件支持有限，可能显示空白，所以看界面请用 `Preview.ets`（它同样带上了最新玻璃/悬浮栏效果）。

### 4. 视觉、设置与动效

**页面骨架**：顶部品牌胶囊栏已去掉；关注页顶部是**悬浮玻璃胶囊头部 FeedHeader**：宽 36%、高 68vp、圆角 26vp、左边距 5%、上边距 10vp，靠左悬浮铺在首页内容之上；内部左侧「关注」24fp 粗体 + 副标题「看看即友们的新鲜事」11fp，不再放刷新按钮（改为单击底栏「关注」回顶并刷新）；玻璃用与底栏同一套 `backgroundEffect(this.bottomGlassEffect())`（标准 radius 36 / saturation 1.9 / 低透明度 tint）以及同款渐变高光、1.5vp 描边和投影；列表首项用 86vp 透明占位（68 + 10 + 8 间隔），初始首卡位于悬浮板块下方，滚动时卡片从悬浮胶囊下方穿过、内容在胶囊内被强模糊成色块；头部 `HitTestMode.None` 不拦截列表手势。底部悬浮 Tab 栏共 5 格：首页（关注）/ 放大镜（发现）/ 黄色圆形发布按钮 / 铃铛（通知）/ 人物（我）；普通 Tab 每项是「线条图标 + 文字」，选中项图标与文字加深、下方黄色短横线渐显；中间发布按钮为 46vp 黄色圆形（#FFD60A）+ 居中黑色加号（sys.symbol.plus，Bold，24vp），带淡黄色柔光阴影，点击打开发动态页；参数统一为栏宽 90%、高 60、圆角 30、底部留 16，Tab 图标 22、文字 11、图标与文字间距 3、下划线 16×2.5。 **首页信息流全屏化**：关注流 `List` 不再用底部 padding 给底栏让位（那样会把内容裁剪在底栏上方），改为 `contentEndOffset(104)`，列表延伸到屏幕底部，卡片与图片可以滚动到悬浮底栏下方、透过半透明玻璃显示；预览页对应用内容末尾 104vp 占位实现同样效果。

**图标**：改用系统 Symbol 矢量图标 `SymbolGlyph(('sys.symbol.xxx'))`（`Glyph(icon, size, color)` 统一 `fontSize` + `fontColor([color])` + `fontWeight(FontWeight.Medium)`，线宽适中、任意字号都清晰）：心形 `heart` / 点赞后 `heart_fill`、评论 `message`、转发 `arrowshape_turn_up_right`、底栏 `house / magnifyingglass / bell / person`；颜色跟随主题（`tc()`），点赞后心形与数字用红色 `#E5484D`（深色 `#FF6B6B`）。卡片上的「赞 / 评论 / 转发」动作行占满整行、三等分居中排布（每项 `layoutWeight(1)`）：关注流卡片图标 20 + 数字 13、间距 6、上边距 12；我的动态卡片图标 19 + 数字 12；详情页三等分图标 21/20/20、数字 14/14/13。`Index.ets` 的卡片心形会调 `toggleLikeItem` 同步更新关注流、搜索、我的动态和详情里的同一条动态，预览页用本地状态直接变红，不联网。

**背景（纯白/纯黑）**：去掉 `AmbientBackdrop` 及所有光斑装饰，根容器直接 `backgroundColor`：浅色模式纯白 `#FFFFFF`，深色模式纯黑 `#000000`。

**玻璃（官方沉浸光感 + 三档强度）**：接入 HarmonyOS 26（API 26）「沉浸光感」系统材质，并按厚度分档，可在设置里切换：

- **应用级开启**：`entry/src/main/module.json5` 中 metadata `{"name": "ohos.arkui.UIMaterial.state", "value": "enable"}`。
- **清透**：顶部栏/面板 `ImmersiveStyle.THIN`；底栏 `backgroundEffect` radius 24、saturation 1.9、浅色玻璃色 `#26FFFFFF`（深色 `#33000000`）；卡片浅色 `#59FFFFFF`、深色 `#591C1C1E` + 渐变高光。
- **标准（默认）**：顶部栏/面板 `REGULAR`（`#2EFFFFFF` / `#2E000000`）；底栏 `backgroundEffect` radius 36、saturation 1.9、浅色玻璃色 `#26FFFFFF`（深色 `#33000000`），底层图片只呈现模糊后的色块、文字不可读，底栏图标与文字保持清晰；卡片浅色 `#73FFFFFF` / 深色 `#731C1C1E` + 渐变高光。
- **浓厚**：顶部栏/面板 `THICK`（`#4DFFFFFF` / `#4D000000`）；底栏 `backgroundEffect` radius 56、saturation 1.9、浅色玻璃色 `#26FFFFFF`（深色 `#33000000`），模糊最强、磨砂更重；卡片浅色 `#99FFFFFF` / 深色 `#991C1C1E` + 渐变高光。
- 说明：DevEco 预览器通常不渲染官方「沉浸光感」系统材质（`isImmersiveMaterialSupported()` 为 false 或降级），预览时走 fallback 玻璃，并强化了玻璃质感：卡片/悬浮栏/面板统一叠加 `linearGradient` 高光渐变（浅色顶部亮白 `#F2FFFFFF` → 中部半透 → 底部冷调半透明 `#B3E4E9F1`；深色顶部 `#E62E2E32` → 底部 `#99141416`），配 1.5vp 纯白描边（深色 `#40FFFFFF`/`#59FFFFFF`）与蓝灰柔和投影（`cardShadow(): #26101828`，半径 20–32）；背景改为纯白后不再用光斑衬托，玻璃感改由「半透明渐变 + 高光描边 + 柔和蓝灰阴影 + 模糊」体现。真机 API 26 有系统材质时渐变自动切为透明，不干扰 `systemMaterial`。
- 深色模式下：`cardBlur()` 返回 `BlurStyle.NONE`，不再使用会发白的系统磨砂材质，卡片/面板用深色半透明底 + 深色渐变 + 描边（避免黑底浅灰色块）；悬浮栏/面板用黑色薄透 tint，描边为 `#40FFFFFF`。
- **系统栏联动**：切换主题时调用 `ApplicationContext.setColorMode` 同步应用深浅色，并通过 `window.setWindowSystemBarProperties` 设置状态栏/导航栏底色与图标色；全屏看图时状态栏临时切换为黑底白字，关闭后恢复。
- **构建提示（已清零警告）**：`build-profile.json5` 的 `compatibleSdkVersion` / `targetSdkVersion` 已改为 `"26.0.0"`，API 26 的 `uiMaterial` / `ImmersiveStyle` / `ImmersiveMaterial` / `systemMaterial` 不再报兼容性警告；页面的 `promptAction.showToast`、`getContext`、`animateTo` 分别换成 `getUIContext().getPromptAction().showToast`、`getUIContext().getHostContext()`、`getUIContext().animateTo`，吐司提示统一走 `toast()` 并包 try/catch，`JikeApi` 的 preferences 读写也包了 try/catch，`List` 补齐 width/height，`Preview.ets` 移除未使用的 `glassPanel`。当前 `hvigorw assembleHap` 输出 0 个 ArkTS 警告。

**深浅色模式（深色模式无浅色色块、文字全白系）**：`themeMode` 取 `system / light / dark`。`darkNow()` 计算当前是否深色；`tc(light)` 把浅色文字色映射为深色对应色（`#111111 → #FFFFFF`、`#333333 → #F2F2F7`、`#666666 → #D1D1D6`、`#888888 → #C7C7CC`、`#999999 → #AEAEB2`、`#0A59F7 → #6EA8FF` 等），`pc(light, dark)` 用于背景/输入框/占位图等；所有 `Text` 都显式设置了 `fontColor`，不再依赖默认黑色字体。`accentBg()` / `onAccent()` 控制强调色块：浅色模式是亮黄 `#FFD60A` + `#111111` 字；深色模式改为深灰块 `#48484A` + 白字（发动态 / 发布 / 发送 / 搜索按钮、头像、选中的选项、开关）；例外是底栏中间的发布按钮：按用户要求始终为亮黄 #FFD60A + 黑色加号，深浅色一致，避免深色界面出现亮黄或浅色块。选择「跟随系统」时用 `resourceManager.getConfigurationSync().colorMode === resourceManager.ColorMode.DARK` 读取系统设置（随下次启动生效）。 另：`cardBlur()` 在深色模式返回 `NONE`，避免系统浅色磨砂造成浅灰卡片；系统状态栏/底部手势条通过 `setColorMode` + `setWindowSystemBarProperties` 跟随深浅色，全屏图片查看时临时变黑。

**设置页**：入口在「我」页右上角「设置」，可调：
- 深浅色模式：跟随系统 / 浅色 / 深色
- 玻璃强度：清透 / 标准 / 浓厚
- 页面切换动画：开关（关闭后所有 `TransitionEffect` 退化为 `IDENTITY`，Tab 指示条动画时长归 0）
- 重置为默认设置、**退出登录**（已从「我」页移到设置页底部，红色文字按钮）、关于（v0.1.0）

正式入口的设置改为在 `Index.ets` 启动时通过 `preferences('jike_settings')` 显式读取（`loadSettings`），每次修改立即 `put + flush` 持久化；解决 `PersistentStorage` 重启后未恢复的问题。`Preview.ets` 的设置只做本地演示、不保存。

**动态卡片**：卡片上不再放「详情 ›」文字按钮，整张卡片（包括空白区域）都可点击进入详情；`Index.ets` 的 `PostCard`（关注流、搜索、我的动态共用）以及 `Preview.ets` 里的关注流 / 我的动态 / 搜索演示卡片都已改为整卡点击。

**图片放大转场（缩略图 → 全屏 → 缩回原位）**：不再使用 `geometryTransition`（之前打开/关闭时缩略图与大图同时存在导致重叠），改为**手动测量 + 单图变换动画**：

- 点击缩略图时从 `ClickEvent.target.area` 读取缩略图在页面中的 `globalPosition` 与宽高（`openFromThumb`），结合根容器 `onAreaChange` 记录页面尺寸与原点，算出起始缩放 `scale = 缩略图宽 / 页面宽` 和起始 `position`（`viewerX/viewerY = 缩略图中心 - 页面中心`）。
- 打开：先设置 `previewOpen = true` 并让全屏 Image 以起始 `position + scale` 渲染一帧（此时缩略图因 `previewOpen` 被隐藏，不会同时出现两张图），30ms 后 `animateTo(320ms, FastOutSlowIn)` 把 `scale → 1`、`position → (0,0)`、`backdropAlpha → 1`，看起来就是从缩略图位置放大到全屏。
- 关闭：`animateTo(280ms)` 把唯一的大图缩回 `targetTransform(previewKey)` 的缩略图位置/尺寸，`backdropAlpha → 0`；动画 `onFinish` 时才把 `previewOpen` 置回 `false`、恢复缩略图并重置缩放/位移，因此整个缩回过程中不会出现原图与缩略图重叠。
- 缩略图图片加了 `onTouch` 的 `stopPropagation`，点图放大时不会顺带触发整卡点击进入详情；缩略图外层仍保留同尺寸 `Stack` 占位，隐藏时卡片不重排。
- 查看器支持双指缩放（1–4 倍）与放大后单指拖动；`Index.ets` 与 `Preview.ets` 实现一致。
**稳定性与体验修复（本轮全面检查）**：

- **系统返回键/手势**：新增页面级 `onBackPress()`：全屏看图 → 关闭查看器；详情/发动态/设置 → 返回上一层（发动态有草稿先确认）；主界面非关注 Tab → 回到关注 Tab；不再一按返回就退回桌面。
- **点赞体验**：动态点赞改为乐观更新 + 同一动态互斥 + 失败仅回滚点赞字段；评论点赞按评论 id 更新/回滚，避免列表刷新或并发翻页时回滚错评论。
- **竞态与重复**：详情请求带序号，切换动态后旧详情/旧评论晚返回不会覆盖新页面；搜索以最后一次请求为准；动态流/通知翻页按 id 去重；评论加载更多防重复并显示加载中。
- **失败不清空**：已有动态/通知时刷新或加载更多失败只弹 toast，不再用错误页顶掉已有内容；点赞、评论、通知等操作失败均给出明确原因。
- **Token 续期**：401 刷新改为 single-flight，多个并发请求只发一次 refresh；refresh token 失效时提示「登录已失效，请到「我 → 设置」退出登录后重新登录」。
- **设置持久化与即时反馈**：改用 `preferences('jike_settings')` 读写；修复设置页选中胶囊高亮不会随点击更新的问题（内联响应式样式）；重置默认设置会同步恢复主题、玻璃与动画。
- **深色模式与系统栏**：深色模式关闭浅色系统磨砂避免卡片发灰；同步应用级 colorMode，状态栏/底部导航栏跟随深浅色；全屏看图时临时切换为黑底白字。
- **输入体验**：发动态/评论/搜索提交后自动失焦收起键盘；发动态表单用 `Scroll` 包裹且内容顶对齐，键盘弹起不遮挡；发动态支持 2000 字计数与放弃确认。
- **通知真实数据解析 + 精简分类**：兼容 `actionItem.users/actionItem.content`，动作从枚举映射成中文，显示触发者头像/昵称、评论内容与「等 N 人」，日期统一压缩为 `YYYY-MM-DD` 避免挤压动作文案；消息页只保留「点赞」「提到你」两个分类并改为横线分隔的扁平列表，顶部标题与刷新按钮已移除，切到通知 Tab 时静默刷新；通知列表同样延伸到悬浮底栏下方。
- **退出登录**：设置页退出登录增加二次确认；退出时清空列表、取消/重置各 loading 与互斥集合，避免旧账号状态残留。

**最新一轮（关注人状态 Story / 官方挤开动画）**：

- **入口与布局**：在首页悬浮「关注」玻璃胶囊右侧新增等高的**状态玻璃条**（宽 52%、高 68vp、左边距 43%、上边距 10vp、圆角 26vp），复用同一套 `bottomGlassEffect()` / 渐变高光 / 1.5vp 描边 / 投影，内部横向 `Scroll` 放圆形头像与下方 ID：首项「我的状态」使用自己头像 + 黄色加号徽标，点击调用系统 `PhotoViewPicker` 选图；后面为关注人的状态，按**最近更新时间倒序**排列（`followingFeed` 返回有状态的人，再逐用户 `listUserStories` 取得图片与 `createdAt` 后客户端排序）。
- **堆叠状态**：同一用户有多条状态（`group.stories.length > 1`）时，在主头像彩色渐变环后方再叠两层略微旋转/错位的圆环（橙 `#FF9F0A` / 粉 `#FF4D8D`），形成可展开的堆叠视觉；单条状态显示单层黄橙粉渐变环。
- **官方展开/收回动画**：头像项与全屏 `StoryViewer` 根节点绑定同一 `geometryTransition('story_hero_' + userId)`；点击时 `getUIContext().animateTo({ duration: 520, curve: Curve.FastOutSlowIn }, ...)` 同时完成：① 全屏查看层从头像位置展开；② 左侧「关注」胶囊 `translate(-180vp)` + 轻微缩小 + 淡出，形成被状态**挤开**的效果；③ 状态条向右下轻退缩小淡出。关闭时同组状态反向恢复，全屏层缩回原头像位置。全屏层外包一层普通 `Stack` 并 `onTouch stopPropagation`，避免 `geometryTransition` 根节点点击穿透到底层信息流（实测修复）。
- **查看体验**：全屏黑色背景 + `ImageFit.Contain` 原图；顶部多段进度条、作者头像/ID/相对时间、圆形 ✕ 关闭按钮；中间左右半屏点击切换上一条/下一条；每条默认 5 秒自动切换，最后一条结束自动关闭；打开与切换时调用 `/1.0/stories/read` 标记已读；状态文字取自 `textLabels[0]` 显示在底部半透明圆角条；进入/退出时状态栏同步切黑底白字/恢复主题色；记录 `onBackPress` 优先关闭 Story。
- **发布自己的状态**：选图后进入 `StoryComposeView` 预览（黑底 `Contain` 预览区、最大 140 字可选文字、独立玻璃胶囊「取消」与黄色胶囊「发布状态」）；发布调用 `JikeApi.uploadStoryImage(uri)`：从 `upload.ruguoapp.com/token?bucket=jike&uploadType=PIC` 取 `uptoken` → 读取所选图片字节 → 以标准 multipart 表单（字段 `token` + `file`）上传 `upload.qiniup.com` 取回 `key` → `POST /1.0/stories/add`（`pictureKey`、`isPrivate:false`、`textLabels`、`silentMentionUserIds:[]`）。上传实现改为 `http.request` + `ArrayBuffer` multipart，避免 `request.uploadFile` 的 syscap 警告（当前构建已恢复 0 个 ArkTS 警告）；未在真实账号上执行公开发布测试，只验证了上传凭证/七牛上传响应链路与发布界面交互。
- **接口与模型**：`Models.ets` 新增 `ApiStoryPicture` / `ApiStory` / `StoryUi` / `StoryGroupUi`，`ApiUser` 补 `storyStatus`；`Normalize.ets` 新增 `toStoryUi`（照片优先 `picUrl`，回退 `middlePicUrl/smallPicUrl/thumbnailUrl`）与 `toStoryGroupUi`（按 `createdAt` 最新在前排序并生成相对时间）；`JikeApi.ets` 新增 `getFollowingStories`、`getUserStories`、`markStoryRead`、`createStory`、`getUploadToken`、`uploadStoryImage`。

**最新一轮（动态预览 / 置顶标识 / 悬浮玻璃头 / 转发页 / 详情 / 发动态）**：

- **评论/提及等消息增加相关动态预览**：`NoticeView` 的预览块条件由 `n.isLike` 扩展为 `n.isLike || n.isMention`；评论、回复、在问题下提到你等消息在评论正文下方显示「原动态」小标签 + 预览块（缩略图或黄色引号占位块 + 最多两行原动态正文截断，空正文回退「图片动态 / 原动态暂不可见」）；点赞消息保持无标签直接显示预览。
- **主页置顶动态标识**：`Models.ets` 新增 `ApiPostPinned { personalUpdate?: boolean }`，`ApiPost` 补 `pinned`，`PostUi` 新增 `pinned: boolean`；`Normalize.toPostUi` 在 `post.pinned.personalUpdate === true` 时置真，`emptyPostUi/copyPost` 同步字段；`PostCard` 与 `DetailView` 在时间左侧渲染黄色「置顶」圆角小胶囊（`#FFF4CC` / 深色 `#3A3320`，文字 `#8A6D00`）。实测「我」页第一条置顶动态（个人更新 pinned 为 true）正确显示「置顶」，普通动态不显示。
- **首页悬浮玻璃头部**：按最新要求将首页「关注」头部改为**悬浮板块**：宽 36%、高 68vp、圆角 26vp、左边距 5%、上边距 10vp，靠左叠在首页内容之上，尺寸适中（按用户标注的红框收窄，不再放大）；背景使用与底栏完全一致的 `bottomGlassEffect()`（清透/标准/浓厚 radius 24/36/56、saturation 1.9/1.35、低透明度玻璃 tint），并加同款 `linearGradient` 高光、1.5vp 描边与柔和投影；标题 24fp + 副标题 11fp。`FeedView` 改为 `Stack`：`List` 全屏化，首项 86vp 透明占位；头部和外层容器 `HitTestMode.None` 让触摸透传给列表；滚动后卡片图片从悬浮胶囊下方穿过，胶囊内只透出模糊色块、文字不可读；已移除上一版的整宽玻璃带与过渡条。
- **转发二级界面**：`RepostView` 去掉顶部标题/返回板块；内容顺序改为**原动态内容预览在最上方，配文输入框紧挨着放在原动态下方**（输入框高度 140、2000 字计数），底部仅保留「取消 / 转发」两个按钮；`onBackPress` 与取消按钮都走 `cancelRepost`（有配文弹「放弃转发？」确认），不再出现返回与取消重复；覆盖层保留来源页面，键盘弹起时通过 `KeyboardAvoidMode.RESIZE` 让底部按钮停在键盘上方。发送仍走 `JikeApi.repostPost`（`/1.0/reposts/add`），成功后本地转发数 +1 并通过 `syncFeedPost` 同步。
- **详情与发动态（上一轮）**：详情页顶部只保留独立圆形返回按钮（已删「动态详情」标题条），写评论输入框和发送按钮固定在底部并随键盘上移，评论区紧跟动态卡片；发动态页删「发布动态」标题，取消按钮为独立玻璃胶囊块，发布按钮右侧独立黄色胶囊；首页点赞消息预览和点赞/提到你分类保持上一轮实现。
**上一轮新增（发现 / 话题 / 通知精简）**：

- **底栏「搜索」改为「发现」**：`switchTab(1)` 首次进入调用 `JikeApi.getRecommendFeed`（`POST /1.0/recommendFeed/list`，`limit=30`），解析时复用 `parseFeedPage` 自动过滤公告等非动态项；客户端用 Fisher–Yates 随机洗牌，并把每条动态的圈子/话题抽出来随机取最多 12 个作为顶部话题 chips（横向滚动，可点击进入话题页）；右上角「换一批」重新拉取并洗牌，换一批时话题 chips 同步重排；上滑按 `loadMoreKey` 分页加载并去重、保持已展示的 chips 稳定；点赞状态通过 `syncFeedPost` 与关注流/我的/详情/话题同步。
- **话题页**：`openTopic(topicId, topicName)` + `TopicView`；调用 `JikeApi.getTopicFeed`（`POST /1.0/topics/tabs/square/feed`，body `{ topicId, limit, loadMoreKey }`），每页 20 条，上滑按 `lastId` 续页；按 id 去重、请求序号防竞态；卡片样式复用 `PostCard(item, 'topic')`。入口覆盖卡片 `#话题` 文案、详情页 `#话题` 文案以及发现页随机 chips；`onTouch` 拦截话题点击避免触发整卡进详情。返回逻辑：从关注/发现打开话题 → 返回原主界面（滚动位置保留）；从话题打开动态 → 详情展开在话题层上方（话题页保活），返回一镜到底回到话题原卡片；从动态点话题 → 话题滑入，返回回到原动态详情。
- **通知页分类与扁平化**：`NoticeUi` 新增 `isLike` / `isMention`（`Normalize.toNoticeUi` 按 `LIKE`→点赞，`COMMENT/REPLY/MENTION` 或「评论/回复/提到」→提到你，关注/打招呼/转发不混入）；`NoticeView` 顶部只保留「点赞 / 提到你」两个文字 Tab（选中项黄色下划线），不再有「通知」标题、未读数字和「刷新」按钮，也不再用卡片/圆角/阴影板块，改为头像+文字扁平行与 `Divider` 细横线分隔；`List` 关闭滚动条；进入通知 Tab 自动静默刷新（有旧数据时先保留再替换）。

**上一轮体验更新**：

- **我的动态全部展示**：`loadMyPosts` 自动翻页拉取全部动态并按 id 去重；「我」页改为 `List + LazyForEach`（`MyPostsDataSource`），即使有 193 条历史动态也只创建可视区域附近卡片，解决一次渲染全部卡片导致的卡顿/无响应；资料区动态数显示全部条数。
- **底栏模糊（只留色块）**：底栏改用官方 `backgroundEffect`（radius 按 清透 24 / 标准 36 / 浓厚 56 可调，saturation 1.9，低透明度 `#26FFFFFF` / 深色 `#33000000`），把底栏下方图片真实模糊成色块，同时底层文字完全不可读；保留高光描边与投影。
- **6–9 张图片一行 3 张**：关注流 / 搜索 / 我的动态的 `PostCard` 及详情页主图网格，当图片数为 6–9 张时切换为 3 列方形网格（每张 `width('32%')` + `aspectRatio(1)` + 2% 间距），铺满卡片宽度；其余数量保持原布局。
- **详情官方一镜到底（从哪来回哪去）**：使用 ArkUI 官方 `geometryTransition` 共享元素转场 + `animateTo`：列表 `PostCard` 根节点与 `DetailView` 根容器绑定同一 `post_hero_<id>`；打开详情时源卡片由等高占位替换（`onAreaChange` 缓存卡片高度，列表不跳动），详情根容器从卡片位置与尺寸展开到全屏；返回时反向收回原卡片位置并恢复列表。主界面全程保活，来源 Tab 与滚动位置不变；详情顶部为独立圆形返回玻璃块 + 独立「动态详情」玻璃条，内容 `Scroll` 顶对齐无中部留白。
- **点击底栏「关注」刷新**：移除首页头部刷新按钮；`switchTab(0)` 时 `feedScroller.scrollToIndex(0, ...)` 回到顶部并 `loadFeed(true)` 刷新首页，从其他 Tab 切回关注时同样自动刷新。

**页面切换动效**（都在 `Index.ets` 与 `Preview.ets` 中同步实现，且可一键关闭）：

- **登录 ↔ 主界面 ↔ 详情 ↔ 发动态 ↔ 设置**：登录页/主界面淡入淡出 + 0.96/0.97 缩放；详情/设置从右侧滑入滑出；发动态从底部滑入滑出；统一 380ms、`Curve.FastOutSlowIn`。
- **底部 Tab 切换**：Tab 内容放在 `Stack` 中重叠过渡，旧页 320ms 淡出、新页淡入并从下方 18vp 上滑；Tab 下划线用 `opacity + scaleX` 过渡（240ms）。
- **底栏发布按钮**：位于底栏正中，黄色圆形 + 黑色加号，不参与 Tab 选中态。

### 常见问题

- **应用名 / 包名**：默认是「jikémon」/ `com.example.jikeharmony`。要做正式调试，建议在
  `AppScope/app.json5` 里改成自己的包名（不要使用即刻官方的包名 `com.ruguoapp.jike`，更不要使用官方图标/商标）。
- **二维码扫了没反应**：确认二维码是 2 分钟内生成的；过期后点「重新生成二维码」。
- **登录后接口 401**：点「我」→ 右上角「设置」→「退出登录」重新扫码；如果 refresh token 已失效，只能重新登录。
- **头像和配图哪来的**：`entry/src/main/resources/base/media/` 里有 8 张 AI 生成的演示素材（`avatar_design`、`avatar_xiaobei`、`avatar_me`、`post_reading`、`post_sunset`、`design_ui_1`、`design_ui_2`、`design_detail`），供 `Preview.ets` 的演示卡片使用；正式入口 `Index.ets` 的动态卡片 / 详情 / 搜索用户 / 我的资料优先显示接口返回的 `avatarUrl`，没有头像时回退为首字母圆底。
- **评论为空**：见上文「可能不稳定的接口」。
- **图裂**：即刻图片 CDN 可能限制 Referer 或需要特定 UA；可以在 `Image(url)` 上改用下载后的本地路径。

## 六、已知限制

1. **没有官方推送**：项目没有接入 Push Kit；通知页已去掉手动刷新按钮，改为每次切到「通知」Tab 时静默刷新，上滑加载更多；未读数仍会随之更新但界面不再显示未读数字；点赞/评论/提及消息预览的正文与缩略图来自通知接口的 `referenceItem`（点赞类可能带 `referenceImageUrl`，评论/提及类通常只有正文、无缩略图，统一用黄色引号占位块代替缩略图）。
2. **动态发帖/评论仍只支持纯文字**：用户状态（Story）已支持图片选择与七牛上传（`upload.ruguoapp.com/token` 取凭证 → `upload.qiniup.com` multipart 上传 → `/1.0/stories/add`）；普通动态与评论的图片/视频上传尚未接入。
3. **没有用户主页 / 收藏 / 关注按钮**：`getUserPosts` 目前只用于「我」页的「我的动态」（现已自动翻页拉全并懒加载展示全部）；转发二级界面只支持文字配文，不支持在转发时附图片/视频（发动态同样只支持纯文字）；话题页只读展示该话题最新动态并支持分页，不支持关注话题或查看话题简介/成员；综合搜索接口仍保留在 `JikeApi`，但底栏已改为「发现」，界面暂未提供搜索入口。
4. **接口稳定性**：即刻没有官方开放平台，所有接口均为逆向，字段或路径可能改动；已有接口 404 的先例。
5. **合规风险**：非官方客户端可能违反即刻用户协议；请只用自己账号、自用、学习研究，不要公开分发、
   不要上架应用市场，也不要用「即刻」作为应用名或图标对外宣传。

## 七、参考资料

- jike-sdk（MIT/AGPL 开源项目，即刻第三方 SDK）：https://github.com/open-jike/jike-sdk
- dsh-jike（Web API 逆向客户端，本项目登录流程与接口清单的主要参考）：https://www.npmjs.com/package/@zhengjunyao/dsh-jike
- okjike-cli（命令行工具，App API 网关参数抓包说明）：https://github.com/1yx/okjike-cli
- qrcode-generator（MIT，用于 `rawfile/qr.html`）：https://www.npmjs.com/package/qrcode-generator

## 八、免责声明

本项目仅用于学习 HarmonyOS NEXT 开发与 HTTP 接口调用。项目与即刻官方没有任何关联，不保证接口的可用性、
稳定性与合法性。使用本项目产生的任何后果（包括但不限于账号受限、数据丢失、法律纠纷）由使用者自行承担。