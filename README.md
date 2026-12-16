# OpenONU for FiberHome HG5585F (CT)

参考 [OpenONU/OpenONU](https://github.com/OpenONU/OpenONU) 上游源码，通过 GitHub Actions 云编译
**FiberHome HG5585F（中国电信版）** 的 OpenWrt 固件：

> 产物：`fiberhome_hg5585f-ct-squashfs-sysupgrade.itb`（另有 `initramfs-recovery.itb` 救砖镜像）

## 设备信息

| 项目 | 说明 |
| --- | --- |
| 平台 | Airoha AN7581（4× Cortex-A53，`airoha/an7581`） |
| Wi-Fi | MT7916 |
| 有线 | 2.5G + 并行 NAND + 全速 USB 3.0 + `paged-bosa` |
| 内核 | Linux 7.4（`CONFIG_TESTING_KERNEL=y`，自带 BTF） |
| 镜像格式 | UBI FIT `.itb`（跳过 U-Boot 构建） |

## 集成的插件

| 插件 | 来源 | 集成方式 |
| --- | --- | --- |
| `luci-app-harbor-file` 文件管理 | [destan19/luci-app-harbor-file](https://github.com/destan19/luci-app-harbor-file) | 源码 vendor 到 `packages/`，随固件编译 |
| `honk` + `luci-app-honk` eBPF 透明代理 | [daeuniverse/honk](https://github.com/daeuniverse/honk) | 官方 release 静态 musl 二进制（`v0.1.0-beta.7`，full 版）打包为 ipk，LuCI 界面与初始化脚本取自 [daeuniverse/openwrt-packages](https://github.com/daeuniverse/openwrt-packages) |
| `nikki-concord`（Concord 内核 + Zashboard 面板） | [user-7392/nikki-concord](https://github.com/user-7392/nikki-concord) | 官方 release 预编译 ipk（`v0.1.0-r52`，`aarch64_cortex-a53`），构建时校验 SHA256 后合并进 `files/` 覆盖层 |

三个插件在 LuCI 中的入口：

- **文件管理**：harbor-file（需 `luci-compat`，已自动带上）
- **服务 → honk**：默认不开机自启，配好节点与规则后在 LuCI 中启用；doona 面板内嵌（native API）
- **服务 → Nikki Concord**：独立命名空间运行 Concord 内核，内置 Zashboard；Tailscale 组件需在「代理配置 → Tailscale」中按需下载

> honk 与 dae/nikki-concord 同时只能跑一个透明代理，切换前请先停掉另一个服务。

## 使用方法（云编译）

1. 打开本仓库的 **Actions → Build fiberhome_hg5585f-ct OpenONU Firmware → Run workflow**
2. 可选参数：
   - `openonu_ref`：上游 OpenONU 分支/Tag（默认 `main`）
   - `include_recovery`：是否同时编 initramfs 救砖镜像（默认是）
3. 等待编译完成（首次约 2~4 小时），在 **Releases** 下载：
   - `*-fiberhome_hg5585f-ct-squashfs-sysupgrade.itb` — 正常升级
   - `*-fiberhome_hg5585f-ct-initramfs-recovery.itb` — 救砖
   - `SHA256SUMS.txt` — 校验

## 本地仓库结构

```
├── .github/workflows/build-hg5585f-ct.yml   # 云编译工作流
├── packages/
│   ├── luci-app-harbor-file/                # 文件管理（源码）
│   ├── honk/                                # honk 二进制包装包 + init/config
│   ├── luci-app-honk/                       # honk LuCI 界面
│   ├── luci-lib-daeuniverse/                # dae/honk 共享 LuCI 组件
│   └── vmlinux-btf-builtin/                 # BTF 占位包（OpenONU 内核自带 BTF）
├── nikki/install-nikki.sh                   # nikki-concord release ipk → files/ 覆盖层
├── config/hg5585f-ct.config                 # 设备与插件配置片段
└── README.md
```

工作流会自动完成：克隆上游 OpenONU → 拷贝自定义包 → 下载 nikki-concord ipk 合并到 `files/` →
feeds 更新与补丁 → 生成 `.config`（单设备 + PER_DEVICE_ROOTFS）→ `make download` → `make` →
收集 `.itb` → 发布 Release。

## 升级 / 刷机

1. **务必备份原厂分区**（`factory` / `bosa` / `ri` / `reservearea`），刷坏无法恢复
2. 校验 `SHA256SUMS.txt`
3. LuCI → 系统 → 备份/升级，上传 `*-squashfs-sysupgrade.itb`（不勾选保留配置可全新安装）
4. 救砖：使用 `*-initramfs-recovery.itb`

## 相关上游

- 上游固件源码：<https://github.com/OpenONU/OpenONU>
- 文件管理插件：<https://github.com/destan19/luci-app-harbor-file>
- honk（含文档）：<https://github.com/daeuniverse/honk>
- nikki-concord：<https://github.com/user-7392/nikki-concord>

## 免责声明

本仓库仅做固件定制与云编译集成，所有上游代码版权归各自作者所有；固件仅供学习研究，
请遵守所在地法律法规，刷机风险自担。
