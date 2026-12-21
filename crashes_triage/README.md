# 崩溃分诊

这轮 fuzz 0 saved crash，没有真实崩溃可最小化。

CVE-2017-9048 在 `xmlSnprintfElementContent`（valid.c）里的缓冲区长度检查有问题。
用官方修复 commit 的测试用例验证过 ASAN 能抓到：

```xml
<!DOCTYPE a [
<!ELEMENT a (:)>
]>
<a/>
```

栈顶是 `xmlSnprintfElementContent`，能复现说明插桩和 ASAN 链路是通的。
`scripts/triage.sh` 是给真实 crash 用的：逐个喂给 xmllint，抽 ASAN 栈行，人工按栈顶函数归并。

注意 AFL 的 unique crashes 是按边覆盖去重的，不等于不同 bug。
真正分诊要按栈签名归并，报告里写"N 个 AFL crashes 归并出 M 个根因"才有意义。
