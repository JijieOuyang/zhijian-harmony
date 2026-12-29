# 枝间 · Zhijian

<img src="AppScope/resources/base/media/app_icon.png" width="104" alt="枝间的双鸟图标">

**在枝间，听见彼此。**

枝间是用 ArkTS 和 ArkUI 编写的 HarmonyOS NEXT 第三方客户端。你可以浏览关注动态与圈子，查看好友状态，搜索感兴趣的内容，发布图文和参与讨论。

[版本记录](CHANGELOG.md) · [已发布版本](https://github.com/jiaxuanrushi/zhijian-harmony/releases/latest)

| 项目 | 当前版本 |
| --- | --- |
| 应用名称 | 枝间 |
| 包名 | `com.jiaxuanrushi.zhijian` |
| 版本 | `1.4.7` · `1004007` |
| 平台 | HarmonyOS NEXT · API 26 |
| 调试包 | `entry-default-unsigned.hap` |

> **升级说明**　v1.3.x 至 v1.4.5 可直接覆盖安装，包名保持不变。更早的不同包名应用无法自动迁移登录状态和草稿，卸载前请先保留所需内容。
>
> **安装说明**　本地构建的未签名调试包用于 API 26 模拟器，Release 可能落后于主分支。真机需要先签名。后续升级请沿用上述包名与相同签名身份。

> ⚠️ 本项目是个人学习研究项目，与即刻官方（上海若友网络科技有限公司）无任何关系。
> 接口来自网页版的公开逆向成果（`api.ruguoapp.com`），随时可能随官方改动失效；
> 公开分发或上架应用商店前，请自行确认第三方平台授权、商标、备案与内容合规要求；由此产生的账号、法律风险由使用者自行承担。

---

## 更新日志 · v1.4.7

- 「我」直接切换「我的动态 / 相册 / 收藏」。右上角保留圆形设置按钮，移除四宫格和中间菜单。
- 动态底部依次为点赞、评论、转发、收藏。长按动态可复制正文，有可用链接时可复制链接。
- 「发现」优先展示发过帖的圈子。根据当前已加载的个人动态按频次排序，同频时优先近期发布过的圈子，剩余位置用推荐话题补齐。
- 深浅色状态栏、选圈遮罩与窗口背景统一。支持的设备默认使用华为 ArkUI 超厚沉浸材质、触控光效和阴影，可在「我 → 设置 → 玻璃强度」切换。
- [详细更新日志与测试范围](CHANGELOG.md#v147--2026-12-30)

## 更新日志 · v1.4.6

- 「我 → 设置」改用系统返回按钮。「关于」新增 [GitHub 项目地址](https://github.com/jiaxuanrushi/zhijian-harmony)，长按可复制。
- 从转发进入原动态时先展示原作者头像，详情缺少头像时保留已有资料，必要时再查询原作者主页。
- 动态中的网页卡片收为蓝色超链接，优先显示标题，缺少标题时显示域名。外部网页在应用内预览，支持返回、关闭、刷新、复制链接和在外部浏览器打开。
- GitHub 私有仓库需要有访问权限的账号。内置预览使用独立的临时会话，未登录时可从右上角菜单转到已登录的浏览器。

## 更新日志 · v1.4.5

- 相册和看图底栏按需加载，优先展示缩略图，点开后查看对应原图。
- 点击发布页的待发图片可以看大图和切换图片。关闭圈子选择器后不会再显示上次搜索的结果。
- 状态评论增加分页和重试。发现、通知、圈子、关注与粉丝列表支持点按加载更多，防止循环加载同一页。
- 收藏同时保留正文、转发原文及链接标题的摘要。旧记录仍可读取，原先未保存的字段无法恢复。
- 主页下拉刷新等待本次动态请求结束。「我 → 设置 → 关于」显示当前安装包的版本。

### 验证与运行

在项目根目录用 Node.js 24 运行 `node --test tests/*.mjs`。离线测试执行 ArkTS 事件处理方法，网络、剪贴板和设备选择器使用替身。

Windows 连接本地模拟器后执行 `.\run-emulator.ps1` 构建并覆盖安装。已有本次构建产物可执行 `.\run-emulator.ps1 -InstallOnly`。可加 `-StartEmulator -DeviceName 'Mate 90 Pro'` 启动已创建的设备。若同时运行多台模拟器，使用 `-Target 127.0.0.1:5555` 指定 HDC 中对应的本地地址。脚本会核对包名和版本，默认 DevEco Studio 目录为 `D:\DevEco Studio`，可通过 `-DevEco` 指定其他目录。

[1.4.4 及更早版本](CHANGELOG.md)

## 更新日志 · v1.4.3

- 手机号登录改用短信服务的明确受理结果，支持粘贴带 +86 的号码。区分限流、网络错误和额外验证，发送失败不会启动倒计时。
- 断网首次打开时提供重试页，已有内容保留在屏幕上。恢复联网后补载缺失的内容，不会自动重发短信或提交动态。
- 列表滚动到系统栏下方，顶部渐隐并避开系统图标，底部手势条悬浮在内容上。启用「滑动时收起底栏」后，停滑约 0.9 秒再展开。
- 自己和他人的主页自动逐页加载可见动态，按动态 ID 去重，到末页显示实际条数。取消单独统计入口。
- 收藏支持按作者、正文、转发内容和链接标题搜索。

短信投递依赖第三方服务，未使用真实手机号验证。真机安装须使用与旧版相同的签名。

## 更新日志 · v1.4.2

- 个人主页接近页尾时自动续页，失败后可以重试。接口缺少动态总数时先显示已加载下限，轻点「统计总数」按动态 ID 去重统计可见动态。
- 「我 → 设置」新增「显示状态板块」和「滑动时收起底栏」。两种主题浅色模式均用白底，底栏优先使用 ArkUI 系统材质。
- 状态保留赞数和评论，移除点赞名单。统一使用「收藏」，继续按账号保存在本机。移除网页版入口，保留动态内的外部分享链接。
- [更新说明与验证记录](CHANGELOG.md)

## 更新日志 · v1.4.1

- 关注页置顶后再次点击「关注」可见刷新进度。多图状态显示张数，左右滑动或点按照片两侧即可切换。
- 动态单图缩小，链接使用独立卡片，视频可点按预览。「我」页原有四个快捷入口移入更多菜单。
- 发现页按需加载，列表优先使用缩略图。模拟器减少实时模糊，真机保留玻璃材质。详见[验证记录与使用限制](CHANGELOG.md)。

## 更新日志 · v1.4.0

- 点击评论数定位评论区，点击头像或昵称访问主页，点击正文回复。支持一张评论配图、作者标识和接口附带的回复预览。
- 「发现」支持本机搜索历史及网页版链接直达。「通知」新增全部分类。「我」新增本机收藏、相册、常用圈子和网页版入口。
- 切回发现保留位置。关注支持下拉刷新，图片预览改用系统帧回调和弹簧曲线，动态更新只刷新受影响的懒加载项。
- API 26 模拟器通过覆盖安装验证，离线回归测试 24 项通过。详见[本版验证与边界](CHANGELOG.md)。

## 更新日志 · v1.3.1

- 「我 → 设置 → 主题配色」只保留森林绿和活力黄。默认使用森林绿，旧版其他配色自动回到森林绿。
- 切回关注页继续阅读，再点一次「关注」回顶刷新。长列表按需创建卡片，翻页失败可在底部重试。
- 扫码登录使用原生二维码。修复切换登录方式后旧码回显、短信倒计时重置和状态评论面板打开时自动翻页的问题。
- 缩短页面、底栏、图片和详情过渡时间，动画开关同时控制看图回弹和加载插画。

[完整版本记录](CHANGELOG.md) · 在项目根目录用 Node.js 24 执行 `node --test tests/*.mjs` 可运行离线回归测试。

## 更新日志 · v1.1.1

本次修复从动态进入圈子、再打开另一条动态时的串图和返回问题。多图预览可左右滑动切换，发帖选圈时按返回会先收起选圈面板。发现页增加搜索分类，主页区分接口总数和已加载条数。

草稿、最近圈子、个人动态缓存和访客记录按账号保存。旧版未标明所属账号的缓存保留在本机，升级后不自动导入。详见 [v1.1.1 更新日志](CHANGELOG.md)。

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
- 登录方式：**扫码登录**（用即刻 App 扫一扫确认）或**手机号 + 短信验证码登录**（+86，短信请求使用网页端接口），不需要抓包

## 二、已实现的功能

| 模块 | 功能 | 对应接口 |
| --- | --- | --- |
| 登录 | 扫码登录（生成二维码、轮询确认）与手机号验证码登录（服务端受理后倒计时 60 秒、登录后保存 token）、401 自动刷新 | `POST /sessions.create`、`GET /sessions.wait_for_confirmation`、`POST https://web-api.okjike.com/api/graphql`（GetSmsCode、MixLoginWithPhone）、`POST /app_auth_tokens.refresh` |
| 状态（Story） | 关注页顶部居中显示**关注人状态玻璃条**：圆形头像 + 下方 ID（「我的状态」入口带头像与主题色加号），关注的人按最近更新时间倒序排列；同一用户多条状态时在头像右下显示张数；点击头像时整块头部玻璃面板用官方 `geometryTransition` 原位放大为状态界面（模糊度沿用头部玻璃），返回时缩回原位；顶部保留全部好友头像可随时切换；同一用户多条按最新在前显示分段进度条，5 秒自动切换、横滑或点按左右半屏切换，点 ✕ 或系统返回收回原位；自动调 `/1.0/stories/read` 标记已读；自己的「我的状态」打开系统图库选图，预览页可填 140 字文字，发布时取七牛上传凭证 → multipart 直传七牛 → 调 `stories/add` 发布 | `GET /1.0/stories/followingFeed`、`GET /1.0/stories/listUserStories?username=`、`POST /1.0/stories/read`、`POST /1.0/stories/add`、`GET https://upload.ruguoapp.com/token?bucket=jike&uploadType=PIC`、`POST https://upload.qiniup.com` |
| 关注 | 关注动态流、上滑加载更多；**页面内刷新按钮已移除**，从其他页切回时保留阅读位置，再点「关注」回顶刷新（刷新/加载更多失败保留已有内容并提示，分页按 id 去重） | `POST /1.0/personalUpdate/followingUpdates` |
| 详情 | 单条动态详情；顶部只保留独立圆形返回玻璃块（已移除「动态详情」标题板块）；以覆盖层打开并保活主界面，返回时回到来源 Tab 与原滚动位置；写评论输入框与发送按钮固定在最下方并适配键盘缩放（`KeyboardAvoidMode.RESIZE`），评论区紧跟动态卡片，Scroll 顶对齐避免短内容中部留白；转发图标可点开转发二级界面 | `GET /1.0/originalPosts/get?id=` |
| 话题 | 动态卡片、详情页中的 `#话题` 以及「发现」页的常用与推荐话题都可点击进入话题页；独立圆形返回按钮 + 话题名玻璃标题条 +「最新动态」；只看该话题最新的相关动态，上滑自动分页加载（按 `lastId` 续页、按 id 去重）；从关注/发现进入话题返回原列表，从话题点开动态返回话题，从动态点话题再返回详情 | `POST /1.0/topics/tabs/square/feed` |
| 互动 | 点赞 / 取消点赞：卡片与详情页都用线条心形图标 + 数量，点后图标和数字变红；**乐观更新 + 单条互斥**，失败只回滚点赞字段并同步关注流/发现/话题/搜索/我的动态/详情；评论、转发也用线条图标 | `POST /1.0/originalPosts/like`、`/unlike` |
| 转发 | 转发二级界面：关注流卡片与详情页的转发图标可点击，全屏覆盖层从底部滑入并保留来源页面；**已移除顶部标题/返回板块**，原动态内容预览放在最上方，配文输入框紧挨着放在原内容下方（可不填，2000 字计数），底部只保留「取消 / 转发」两个按钮（取消/系统返回如有草稿弹窗确认；键盘弹起时页面缩放、按钮停在键盘上方）；发送调用 `POST /1.0/reposts/add`（body：`{ content, syncComment: false, targetId, targetType }`，转发动态时 `targetType=REPOST`），成功后本地转发数 +1 并同步各列表/详情 | `POST /1.0/reposts/add` |
| 评论 | 评论列表（每条评论左侧显示评论者头像，接口无头像时回退首字母圆底）、加载更多（防重复、按 id 去重）、发评论（输入框回车发送并收起键盘）、**评论点赞/取消点赞**（按评论 id 乐观更新 + 单条互斥 + 失败回滚） | `POST /1.0/comments/listPrimary`、`POST /1.0/comments/add`、`POST /1.0/comments/like`、`POST /1.0/comments/unlike`（body：`{ targetType: "ORIGINAL_POST", id: commentId }`） |
| 发帖 | 底栏「＋」打开发布页，支持文字、最多 9 张图片和圈子选择。草稿保留文字和所选圈子，不保留图片。 | `POST /1.0/originalPosts/create` |
| 发现 | 底栏原「搜索」改为「发现」：调用动态广场推荐流，过滤掉公告类内容后由客户端随机洗牌，展示来自不同圈子/板块的随机内容；顶部优先展示常发圈子，剩余位置由推荐话题补齐，点按进入话题页，右上角「换一批」重新获取并洗牌，上滑分页加载；数据即时同步点赞状态 | `POST /1.0/recommendFeed/list` |
| 搜索 | 从发现页顶部进入，按综合、动态、用户和圈子切换。综合结果缺少圈子时另行补查。 | `POST /1.0/search/integrate`、`POST /1.0/users/topics/search` |
| 通知 | 消息页精简为「点赞」「提到你」两个分类切换：点赞归入赞了动态/评论；评论、回复、提到归入「提到你」；关注/打招呼等不再混入。去掉顶部「通知」标题和「刷新」按钮，消息改为扁平行 + 细横线分隔（无卡片/圆角板块）；**点赞消息下方展示被点赞动态的缩略图 + 部分文字**（`referenceItem.referenceImageUrl` 作缩略图，无图动态用引号占位块 + 最多两行文字截断）；**评论 / 回复 / 提到等「提到你」消息也增加相关动态预览**（`referenceItem.content` 显示原动态正文，评论/提及类接口通常不返回缩略图，使用引号占位块，并在预览上方标「原动态」）；保留触发者头像/昵称、中文动作、评论内容、多用户「等 N 人」与上滑加载更多；切到通知 Tab 时静默刷新并保留已有数据直到新数据返回 | `POST /1.0/notifications/list`、`GET /1.0/notifications/unread` |
| 我的 | 查看本人资料（头像、昵称、@即刻号、简介、关注/粉丝/动态数），支持「我的动态 / 相册 / 收藏」三栏切换。「我的动态」首屏加载 20 条，进入主页后自动串行续页，离开后暂停。在末页按去重后的实际可见内容显示数量。访客页标明本机记录时间；**置顶动态**（接口 `pinned.personalUpdate === true`）在卡片时间左侧显示主题色「置顶」小胶囊，详情页作者行同样显示；`usernameSet=false` 或 username 是 UUID/纯数字等原始 ID 时不展示原始号码，显示「未设置个人账号标识」 | `GET /1.0/users/profile?username=`、`POST /1.0/personalUpdate/single` |
| 设置 | 主题配色、深浅色模式（跟随系统/浅色/深色）、玻璃强度（清透/标准/浓厚）、显示状态板块、滑动时收起底栏、页面切换动画开关、重置默认设置、**退出登录**（带确认弹窗）、关于；入口在「我」页右上角，设置项用 `preferences('jike_settings')` 持久化，重启后仍生效 | 无（本地设置，`@kit.ArkData` preferences） |
| 图片预览 | 点开缩略图后左右滑动切图，双击或双指缩放，放大后单指拖动。原比例下可下滑关闭，也可点击或用系统返回关闭。 | ArkUI `Swiper`、组合手势与缩放动画 |
| 视觉 | 关注页顶部为可随滚动收起的好友状态栏，底部为悬浮导航栏与主题色发布按钮。支持明暗主题、玻璃强度与过渡动画设置。 | `uiMaterial.ImmersiveMaterial`、`backgroundEffect`、`geometryTransition` |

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
2. 用 ArkUI 原生 `QRCode` 组件将以下内容渲染为二维码。

   ```
   jike://page.jk/web?url=<encodeURIComponent("https://www.okjike.com/account/scan?uuid=" + uuid)>&displayHeader=false&displayFooter=false
   ```

3. 用即刻 App 的「扫一扫」扫描二维码 → 手机上点确认。
4. App 在上次请求结束 2 秒后再次请求 `GET /sessions.wait_for_confirmation?uuid=<uuid>`：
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
- 评论请求区分 `ORIGINAL_POST` 和 `REPOST`。暂不支持给转发动态点赞。

### 3. 可能不稳定的接口

- `POST /1.0/comments/listPrimary`（评论列表）和 `POST /1.0/topics/tabs/*/feed`（圈子动态）来自移动端 SDK 的路径，
  没有像关注流那样被长期验证。如果评论加载不出来，界面会显示「评论加载失败，请检查网络」和重试入口，不影响其他功能。

## 四、工程结构

```
zhijian-harmony/
├── AppScope/
│   ├── app.json5                    # 包名 com.jiaxuanrushi.zhijian（升级时保持不变）
│   └── resources/base/              # 应用名称「枝间」、图标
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
        │   ├── pages/Brand.ets      # 主题配色与加载插画
        │   ├── pages/Index.ets      # 主要界面：登录/关注/发现/话题/通知/我/详情/发动态/设置/图片预览
        │   ├── pages/WebPreview.ets # 应用内网页预览
        │   ├── util/WebLinks.ets    # 网页地址校验与动态链接展示
        │   └── pages/Preview.ets    # 早期演示数据预览页（不联网，给 Previewer 用；最新功能以 Index.ets 为准）
        └── resources/
            └── base/profile/main_pages.json
```

## 五、编译、签名与预览

> v1.4.7 已使用 DevEco Studio 自带的 Hvigor 构建，并通过 `hdc install -r` 在 API 26 模拟器上覆盖安装。调试包路径为 `entry/build/default/outputs/default/entry-default-unsigned.hap`，真机安装需要签名。

### 1. 编译

1. 安装 **DevEco Studio 26.0.1 或更新版本**（自带 HarmonyOS SDK API 26；本项目在 DevEco Studio 26.0.1 / API 26 上构建通过）。
2. `File → Open` 选择 `zhijian-harmony` 目录，等待 Sync 完成。
3. 命令行构建（已验证，未配置签名时会输出 unsigned HAP）：

```powershell
$env:DEVECO_SDK_HOME = "D:\DevEco Studio\sdk"
$env:JAVA_HOME = "D:\DevEco Studio\jbr"
$env:PATH = "D:\DevEco Studio\tools\node;D:\DevEco Studio\tools\ohpm\bin;D:\DevEco Studio\tools\hvigor\bin;$env:PATH"
cd zhijian-harmony
hvigorw assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
```

### 2. 签名（安装到真机前必须做）

真机安装前请为 HAP 签名。最省事的是 DevEco Studio 的自动签名：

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
3. 等编译完成后即可看到界面：关注流（两张示例动态卡片已换成 AI 生成的头像和配图；底栏中间主题色圆形「＋」按钮打开发动态（顶部品牌栏已去掉））→ 点卡片进入「详情」示例（可点赞）→ 点图片可全屏放大（双指缩放/拖动/点空白或 ✕ 关闭）→ 底部 Tab 切换「搜索」「通知」「我」（注意：Preview.ets 是早期演示页，底栏仍显示旧「搜索」，最新「发现 / 话题 / 通知分类」以正式入口 Index.ets 为准）；「我」页资料下方带两条「我的动态」演示卡片，右上角「设置」可体验深浅色模式、玻璃强度三档、切换动画开关与「退出登录」（退出登录已从「我」页移到设置页，预览页点击只弹演示提示）；「发动态」可打开模拟发布页（可输入文字、点发布，演示用不会真的发送）。
4. 每个示例块都对应正式页面 `pages/Index.ets` 的样式，方便先看效果、再决定要不要签名跑真机。

> 正式入口 `pages/Index` 会读取现有登录状态。离线查看演示数据可使用 `Preview.ets`。

### 4. 视觉与交互

- `pages/Brand.ets` 提供两组深浅色方案、配色切换组件和双鸟插画。正式页与演示页共用主题配置。
- 森林绿使用 `#146B58` 作为主色，暖白色 `#F7F8F4` 作为背景，深色模式的强调色为薄荷绿 `#ADE4CB`。通知圆点和状态环使用珊瑚橙 `#FF805F`。
- 活力黄沿用旧版配色，浅色使用亮黄 `#FFD60A` 配黑字，深色使用 `#48484A` 配白字。底部发布键始终为亮黄配黑色加号。
- 关注页的好友状态栏随阅读滚动收起。底部导航保留半透明效果，发布按钮跟随主题切换，未读通知在铃铛旁显示圆点。
- 正式页会在本机保存主题、明暗模式、玻璃强度和动效开关。演示页不保存设置。
- 在模拟器上验证时，请分别检查桌面图标、扫码与手机号登录布局、搜索、主题切换、系统返回和多图预览。未签名调试包不包含任何测试账号。

### 常见问题

- **应用名 / 包名**：当前为「枝间」/ `com.jiaxuanrushi.zhijian`。对外发布前请确认包名、签名、软件著作权与应用市场信息一致；不要使用即刻官方的名称、图标或包名 `com.ruguoapp.jike`。
- **二维码扫了没反应**：确认二维码是 2 分钟内生成的；过期后点「重新生成二维码」。
- **登录后接口 401**：点「我」→ 右上角「设置」→「退出登录」重新扫码；如果 refresh token 已失效，只能重新登录。
- **头像和配图哪来的**：`entry/src/main/resources/base/media/` 里有 8 张 AI 生成的演示素材（`avatar_design`、`avatar_xiaobei`、`avatar_me`、`post_reading`、`post_sunset`、`design_ui_1`、`design_ui_2`、`design_detail`），供 `Preview.ets` 的演示卡片使用；正式入口 `Index.ets` 的动态卡片 / 详情 / 搜索用户 / 我的资料优先显示接口返回的 `avatarUrl`，没有头像时回退为首字母圆底。
- **评论为空**：见上文「可能不稳定的接口」。
- **图裂**：即刻图片 CDN 可能限制 Referer 或需要特定 UA；可以在 `Image(url)` 上改用下载后的本地路径。

## 六、已知限制

1. **没有官方推送**：项目没有接入 Push Kit；通知页已去掉手动刷新按钮，首次访问、出现未读或再点当前「通知」时刷新，上滑加载更多；未读数仍会随之更新但界面不再显示未读数字；点赞/评论/提及消息预览的正文与缩略图来自通知接口的 `referenceItem`（点赞类可能带 `referenceImageUrl`，评论/提及类通常只有正文、无缩略图，统一用引号占位块代替缩略图）。
2. **媒体和草稿**　普通动态和状态支持选图。评论可带一张图片，转发配文仍限文字。有可播放地址的视频支持点按预览，地址缺失、超时或播放失败时在播放器内提示。草稿不会保存待发图片，重新打开发布页后需要重新选图。
3. **本机数据**　收藏按账号保存 100 条以内的摘要，搜索历史最多 8 项。相册展示已加载的个人动态图片，发现页常用话题根据本账号近期成功发布和已加载动态统计，最多显示 12 个话题。云收藏、完整的已加入圈子列表、日记发布、会员编辑等尚未原生接入。
4. **数据范围**　支持通过发现页搜索及访问用户主页。用户分类仅筛选综合接口本次返回的数据。访客接口提供今日计数和最近一位访客，本机记录不能反映完整访问历史或实际来访时间。
5. **接口稳定性**：即刻没有官方开放平台，所有接口均为逆向，字段或路径可能改动；已有接口 404 的先例。
6. **合规风险**：非官方客户端可能违反即刻用户协议；对外分发或上架前，请确认平台授权、商标、备案与内容合规要求，不要使用「即刻」官方名称或图标对外宣传。

## 七、参考资料

- jike-sdk（MIT/AGPL 开源项目，即刻第三方 SDK）：https://github.com/open-jike/jike-sdk
- dsh-jike（Web API 逆向客户端，本项目登录流程与接口清单的主要参考）：https://www.npmjs.com/package/@zhengjunyao/dsh-jike
- okjike-cli（命令行工具，App API 网关参数抓包说明）：https://github.com/1yx/okjike-cli

## 八、免责声明

本项目仅用于学习 HarmonyOS NEXT 开发与 HTTP 接口调用。项目与即刻官方没有任何关联，不保证接口的可用性、
稳定性与合法性。使用本项目产生的任何后果（包括但不限于账号受限、数据丢失、法律纠纷）由使用者自行承担。
