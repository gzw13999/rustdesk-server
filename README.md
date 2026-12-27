# 本仓库说明（Fork）

这是 [rustdesk/rustdesk-server](https://github.com/rustdesk/rustdesk-server) 的 fork，基于官方 `1.1.17`（`master`）。下面两处改动针对自建开源服务端时的两个实际问题。官方原文从下方横线之后开始。

## 1. 登录开源 API 服务器后连接超时 / 失败（STCP `KeyExchange`）

官方开源版 `hbbs` 在 TCP `21116` 上不会发起 `KeyExchange`（客户端侧为 `secure_tcp`）握手。RustDesk 客户端配置并登录自建开源 API 服务器（例如 RD Panel、`lejianwen/rustdesk-api`）后，会先等待服务端下发 `KeyExchange`。双方互相等待时，连接远程桌面会卡住约 18 秒，随后超时，或直接报错 `Failed to secure tcp: deadline has elapsed`。

本仓库在官方 `1.1.17` 上移植了该握手（参考上游 [PR #763](https://github.com/rustdesk/rustdesk-server/pull/763)）：当 `hbbs` 持有签名密钥时，原始 TCP 连接会先下发带签名的 `KeyExchange`。客户端完成握手后，后续帧使用 secretbox 加密；未登录 API、以及旧版明文客户端仍按原来的明文流程通信。登录 API 后可以立即完成握手并建立连接。

## 2. 无 AVX / XSAVE 指令集的云服务器启动崩溃（`SIGILL` / Exit 132）

部分云服务器 / KVM 虚拟机未向客户机暴露 `AVX` / `XSAVE`。官方预编译包里的加密依赖会在运行时执行相关指令，进程以 `SIGILL`（`Illegal instruction`）崩溃，退出码为 `132`。参见上游 [issue #511](https://github.com/rustdesk/rustdesk-server/issues/511)、[issue #503](https://github.com/rustdesk/rustdesk-server/issues/503)。

本仓库将 `sha2` 从官方锁定的 `0.10.2` 更新到 `0.10.9`（`Cargo.toml` 中声明为 `sha2 = "0.10.5"`，`Cargo.lock` 解析为 `0.10.9`；其 `cpufeatures` 为 `0.2.17`），使运行时检测同时要求 `XSAVE`。另外新增了 GitHub Actions 工作流 [`.github/workflows/build-noavx.yml`](.github/workflows/build-noavx.yml)（工作流名称 `build-noavx`），用于编译不依赖 `AVX` / `XSAVE` 的 Linux `x86_64` musl 静态二进制：`hbbs`、`hbbr`、`rustdesk-utils`。目标三元组为 `x86_64-unknown-linux-musl`，Actions 产物名为 `rustdesk-server-linux-amd64-noavx`。

## 3. 同步上游与打包

1. 打开本仓库 GitHub 页面，点击 **Sync fork**，把官方上游更新同步到本 fork 的 `master`。
2. 打开 [Actions](https://github.com/gzw13999/rustdesk-server/actions/workflows/build-noavx.yml)，选择工作流 **build-noavx**，点击 **Run workflow**，即可手动编译当前代码的 no-AVX 静态包。构建完成后，在该次运行页面下载产物 `rustdesk-server-linux-amd64-noavx`。
3. 推送 `v*` 或 `noavx-*` 标签时，同一工作流会自动编译，并把上述三个二进制附加到对应的 GitHub Release。

---

# RustDesk Server Program

[![build](https://github.com/rustdesk/rustdesk-server/actions/workflows/build.yaml/badge.svg)](https://github.com/rustdesk/rustdesk-server/actions/workflows/build.yaml)

[**Download**](https://github.com/rustdesk/rustdesk-server/releases)

[**Manual**](https://rustdesk.com/docs/en/self-host/)

[**Configuration & environment variables**](docs/environment-variables.md)

[**FAQ**](https://github.com/rustdesk/rustdesk/wiki/FAQ)

[**How to migrate OSS to Pro**](https://rustdesk.com/docs/en/self-host/rustdesk-server-pro/installscript/#convert-from-open-source)

Self-host your own RustDesk server, it is free and open source.

> [!IMPORTANT]
> **Need more features?** [RustDesk Server Pro](https://rustdesk.com/pricing.html) might suit you better.
>
> **Want to develop your own server?** Start with [rustdesk-server-demo](https://github.com/rustdesk/rustdesk-server-demo), a simpler starting point than this repository.

## How to build manually

```bash
cargo build --release
```

Three executables will be generated in target/release.

- hbbs - RustDesk ID/Rendezvous server
- hbbr - RustDesk relay server
- rustdesk-utils - RustDesk CLI utilities

You can find updated binaries on the [Releases](https://github.com/rustdesk/rustdesk-server/releases) page.

## Configuration

`hbbs` and `hbbr` can be configured with command-line flags, environment
variables, or an `.env` / config file. Run `hbbs --help` or `hbbr --help` to see
the available flags.

The most common options:

| Option | Flag | Env var | Applies to | Purpose |
| --- | --- | --- | --- | --- |
| Key | `-k` | `KEY` | hbbs, hbbr | `hbbs` loads/generates one by default |
| Bind address | `-b` | `BIND` | hbbs, hbbr | Local IP address to listen on (default: all interfaces; requires 1.1.17+) |
| Port | `-p` | `PORT` | hbbs, hbbr | Listening port (hbbs `21116`, hbbr `21117`) |
| Relay servers | `-r` | `RELAY-SERVERS` | hbbs | Override when the relay uses a different address or a non-standard port |
| Force relay | — | `ALWAYS_USE_RELAY` | hbbs | `Y` disables direct connections |
| Log level | — | `RUST_LOG` | hbbs, hbbr | e.g. `debug` (default `info`) |

See **[docs/environment-variables.md](docs/environment-variables.md)** for the
full list of variables, the file/flag/env precedence rules, database and relay
bandwidth tuning, Docker image variables, and examples.

## Installation

Please follow this [doc](https://rustdesk.com/docs/en/self-host/rustdesk-server-oss/)
