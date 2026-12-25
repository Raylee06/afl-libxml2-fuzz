# 崩溃分诊

这轮fuzz 0 saved crash，没有fuzz出来的崩溃可最小化。

CVE-2017-9048在`xmlSnprintfElementContent`（valid.c:1279）里`len`只在入口赋值一次，
后续`strcat(prefix + ":")`后没刷新，导致`content->name`的检查用的是旧的`len=0`。
`xmlValidBuildContentModel`传入的栈缓冲区是`char expr[5000]`，
构造`:`两侧总长>=4998且单侧<=4990的`<!ELEMENT>`声明就能溢出：

```xml
<!DOCTYPE a [
<!ELEMENT a (AAAAAAAA:AAAA...(4990个A))>
]>
<a/>
```

`known_poc.xml`（5037字节，8个A+":"+4990个A）用ASAN复现出的栈顶：
`strcat` ← `xmlSnprintfElementContent(valid.c:1279)` ← `xmlValidBuildContentModel(valid.c:544)`
← `xmlValidateOneElement(valid.c:6125)` ← `parseAndPrintFile(xmllint.c:2719)`，
错误类型`stack-buffer-overflow`，见`asan_poc.log`。

`afl-tmin`最小化：5037→5030字节（只减0.14%，99.32%字符已简化，41次执行）。
长度减不动是因为漏洞本身要求`expr[5000]`填满到阈值，删掉任何必需字符就不再触发。
最小化后`poc_min.xml`仍稳定触发同一个`stack-buffer-overflow`（valid.c:1279）。

`scripts/triage.sh`是给真实crash用的：逐个喂给xmllint，抽ASAN栈行，人工按栈顶函数归并。
注意AFL的unique crashes按边覆盖去重，不等于不同bug，真实归并要按栈签名。
