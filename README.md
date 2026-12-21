# afl-libxml2-fuzz

用 AFL++ 对 libxml2 2.9.4 做了一轮模糊测试，记录环境搭建、种子准备、并行 fuzz 和崩溃分诊的过程。

## 环境

Ubuntu 20.04 虚拟机，AFL++ 4.05c（afl-clang-fast + ASAN），libxml2 2.9.4。

## 搭环境时踩的坑

- 20.04 默认的 clang-10 编不了 AFL++ stable（最低要 LLVM 14），换 4.05c 才过。
- GitHub raw 下载被代理拦了证书，wget 加 --no-check-certificate 绕过。
- 从 Fuzzing101 下的 SampleInput.xml 被代理污染成 15KB，官方其实只有 15 字节。

## 跑法

种子用 libxml2 test/*.xml，afl-cmin 从 39 精简到 35。字典用 AFL++ 自带的 xml.dict。
master 加 -D，slave 不加；都开 --valid，CVE-2017-9048 的触发点在 DTD 校验路径上。

```bash
./scripts/fuzz_master.sh
./scripts/fuzz_slave.sh
```

## 结果

跑了两个实例，单实例约 1h41m，合计 230 万次执行，覆盖率 11.92% / 12.48%，stability 98.73% / 99.05%，0 saved crash。

用公开 PoC 验证了 ASAN 链路能抓到 CVE-2017-9048（栈顶 xmlSnprintfElementContent），分诊流程见 crashes_triage/。

## 说明

学习目的，PoC 来自官方修复 commit，不是自己挖的 0day。
