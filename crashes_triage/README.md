# 崩溃分诊

这轮fuzz 0 saved crash，没有真实崩溃可最小化。

CVE-2017-9048在`xmlSnprintfElementContent`（valid.c）里的缓冲区长度检查有问题。
用官方修复commit的测试用例验证过ASAN能抓到：

```xml
<!DOCTYPE a [
<!ELEMENT a (:)>
]>
<a/>
```

栈顶是`xmlSnprintfElementContent`，能复现说明插桩和ASAN链路是通的。
`scripts/triage.sh`是给真实crash用的：逐个喂给xmllint，抽ASAN栈行，人工按栈顶函数归并。

注意AFL的unique crashes是按边覆盖去重的，不等于不同bug。
真正分诊要按栈签名归并，报告里写"N个AFL crashes归并出M个根因"才有意义。
