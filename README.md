# 本仓库说明（Fork）

这是 [rustdesk/rustdesk-server](https://github.com/rustdesk/rustdesk-server) 的 fork，基于官方 `1.1.17`（`master`）。下面两处改动针对自建开源服务端时的两个实际问题。官方原文从下方横线之后开始。

## 1. 登录开源 API 服务器后连接超时 / 失败（STCP `KeyExchange`）

官方开源版 `hbbs` 在 TCP `21116` 上不会发起 `KeyExchange`（客户端侧为 `secure_tcp`）握手。RustDesk 客户端配置并登录自建开源 API 服务器（例如 RD Panel、`lejianwen/rustdesk-api`）后，会先等待服务端下发 `KeyExchange`。双方互相等待时，连接远程桌面会卡住约 18 秒，随后超时，或直接报错 `Failed to secure tcp: deadline has elapsed`。

本仓库在官方 `1.1.17` 上移植了该握手（参考上游 [PR #763](https://github.com/rustdesk/rustdesk-server/pull/763)）：当 `hbbs` 持有签名密钥时，原始 TCP 连接会先下发带签名的 `KeyExchange`。客户端完成握手后，后续帧使用 secretbox 加密；未登录 API、以及旧版明文客户端仍按原来的明文流程通信。登录 API 后可以立即完成握手并建立连接。

## 2. AVX / XSAVE 指令集与兼容构建

默认构建（标准版）保留完整的 CPU 指令集支持。支持 `AVX` / `XSAVE` 的机器可以使用这些指令，以获得最佳性能。`sha2` `0.10.9` 及其 `cpufeatures` 会在运行时检测 CPU 特性；`Cargo.toml` 中声明为 `sha2 = "0.10.5"`，`Cargo.lock` 解析为 `0.10.9`。

部分云服务器 / KVM 虚拟机未向客户机暴露 `AVX` / `XSAVE`。若进程执行了相关指令，可能以 `SIGILL`（`Illegal instruction`）崩溃，退出码为 `132`。参见上游 [issue #511](https://github.com/rustdesk/rustdesk-server/issues/511)、[issue #503](https://github.com/rustdesk/rustdesk-server/issues/503)。

打包产物中额外提供 **无 AVX / XSAVE 兼容版** `rustdesk-server-linux-amd64-noavx.tar.gz`，作为可选项，供上述环境选用。标准版产物为 `rustdesk-server-linux-amd64.tar.gz`。二者均由 GitHub Actions 工作流 [`.github/workflows/build-linux.yml`](.github/workflows/build-linux.yml)（工作流名称 `build-linux`）编译 Linux `x86_64` musl 静态二进制：`hbbs`、`hbbr`、`rustdesk-utils`，并附带对应的 SHA256 校验文件。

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
