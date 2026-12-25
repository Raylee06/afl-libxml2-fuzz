# afl-libxml2-fuzz

用AFL++对libxml2 2.9.4做了一轮模糊测试，记录环境搭建、种子准备、并行fuzz和崩溃分诊的过程。

## 环境

Ubuntu 20.04虚拟机，AFL++ 4.05c（afl-clang-fast + ASAN），libxml2 2.9.4。

## 搭环境时踩的坑

- 20.04默认的clang-10编不了AFL++ stable（最低要LLVM 14），换4.05c才过。
- GitHub raw下载被代理拦了证书，wget加--no-check-certificate绕过。
- 从Fuzzing101下的SampleInput.xml被代理污染成15KB，官方其实只有15字节。

## 跑法

种子用libxml2 test/*.xml，afl-cmin从39精简到35。字典用AFL++自带的xml.dict。
master加-D，slave不加；都开--valid，CVE-2017-9048的触发点在DTD校验路径上。

```bash
./scripts/fuzz_master.sh
./scripts/fuzz_slave.sh
```

## 结果

跑了两个实例，单实例约1h41m，合计230万次执行，覆盖率11.92%/12.48%，stability 98.73%/99.05%，0 saved crash。

用公开PoC验证了ASAN链路能抓到CVE-2017-9048（栈顶xmlSnprintfElementContent），分诊流程见crashes_triage/。

## 说明

学习目的，PoC来自官方修复commit，不是自己挖的0day。
