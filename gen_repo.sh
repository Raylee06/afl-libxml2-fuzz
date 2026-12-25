#!/bin/bash
cd ~/afl-libxml2-fuzz || exit 1
mkdir -p scripts docs crashes_triage

cat > README.md << 'DOC_EOF'
# afl-libxml2-fuzz

用AFL++对libxml2 2.9.4做了一轮模糊测试，记录环境搭建、种子准备、并行fuzz和崩溃分诊。

## 环境

Ubuntu 20.04虚拟机，AFL++ 4.05c（afl-clang-fast+ASAN），libxml2 2.9.4。

## 搭环境时踩的坑

- 20.04默认的clang-10编不了AFL++ stable（最低LLVM 14），换4.05c才过。
- GitHub raw下载被代理拦了证书，wget加--no-check-certificate绕过。
- 从Fuzzing101下的SampleInput.xml被代理污染成15KB，官方其实只有15字节`<!DOCTYPE a []>`。

## 跑法

种子用libxml2 test/*.xml，afl-cmin从39精简到35。字典用AFL++自带的xml.dict。
master加-D，slave不加；都开--valid，CVE-2017-9048的触发点在DTD校验路径上。

```bash
./scripts/fuzz_master.sh
./scripts/fuzz_slave.sh
```

续跑时脚本已带AFL_AUTORESUME=1，直接重跑即可，afl_out里的queue不会丢。

## 结果

跑了两个实例，单实例约1h41m，合计230万次执行，覆盖率11.92%/12.48%，stability 98.73%/99.05%，0 saved crash。

用依据CVE-2017-9048公开分析构造的PoC验证了ASAN链路，抓到stack-buffer-overflow，栈顶xmlSnprintfElementContent（valid.c:1279），分诊记录见crashes_triage/。

## 说明

学习目的，PoC不是自己fuzz出来的0day。
DOC_EOF

cat > .gitignore << 'DOC_EOF'
libxml2-2.9.4/
AFLplusplus/
afl_out/
*.o
*.a
*.log
__pycache__/
DOC_EOF

cat > docs/setup.md << 'DOC_EOF'
# 环境搭建

## 依赖

```bash
sudo apt update
sudo apt install -y build-essential clang llvm python3-dev python3-pip \
    git wget curl flex bison libglib2.0-dev libpixman-1-dev \
    automake autoconf libtool pkg-config libtool-bin
```

## AFL++ 4.05c

20.04的clang-10编不了stable（最低LLVM 14），所以锁4.05c。

```bash
cd ~
git clone --branch 4.05c --depth 1 https://github.com/AFLplusplus/AFLplusplus.git
cd AFLplusplus
make -j$(nproc) && sudo make install
```

验证看banner：`afl-fuzz 2>&1 | head -3`，能打印版本号就行。注意4.05c没有`-V`版本号选项。

## libxml2 2.9.4

```bash
cd ~/afl-libxml2-fuzz
wget https://download.gnome.org/sources/libxml2/2.9/libxml2-2.9.4.tar.xz
echo "21b2824f9ce56a72296f678103eed5a8446417c07e904e61748affa230ec9072  libxml2-2.9.4.tar.xz" | sha256sum -c -
tar xf libxml2-2.9.4.tar.xz
cd libxml2-2.9.4

CC=afl-clang-fast CXX=afl-clang-fast++ \
CFLAGS="-fsanitize=address -g -O1" \
CXXFLAGS="-fsanitize=address -g -O1" \
LDFLAGS="-fsanitize=address" \
./configure --disable-shared --without-debug --without-ftp \
  --without-http --without-legacy --without-python LIBS='-ldl'
make -j$(nproc)
./xmllint --memory ./test/wml.xml
```

## 种子和字典

```bash
cp test/*.xml ~/afl-libxml2-fuzz/seeds/ 2>/dev/null
printf '<!DOCTYPE a []>' > ~/afl-libxml2-fuzz/seeds/SampleInput.xml
wget --no-check-certificate -O ~/afl-libxml2-fuzz/dictionaries/xml.dict \
  https://raw.githubusercontent.com/AFLplusplus/AFLplusplus/stable/dictionaries/xml.dict

cd ~/afl-libxml2-fuzz/libxml2-2.9.4
afl-cmin -i ~/afl-libxml2-fuzz/seeds -o ~/afl-libxml2-fuzz/seeds_min -- \
  ./xmllint --memory --noenc --nocdata --dtdattr --loaddtd --valid --xinclude @@
```
DOC_EOF

cat > scripts/fuzz_master.sh << 'DOC_EOF'
#!/bin/bash
cd ~/afl-libxml2-fuzz/libxml2-2.9.4
AFL_AUTORESUME=1 AFL_SKIP_CPUFREQ=1 AFL_I_DONT_CARE_ABOUT_MISSING_CRASHES=1 \
afl-fuzz -m none -i ~/afl-libxml2-fuzz/seeds_min -o ~/afl-libxml2-fuzz/afl_out \
  -s 123 -x ~/afl-libxml2-fuzz/dictionaries/xml.dict -D -M master -- \
  ./xmllint --memory --noenc --nocdata --dtdattr --loaddtd --valid --xinclude @@
DOC_EOF

cat > scripts/fuzz_slave.sh << 'DOC_EOF'
#!/bin/bash
cd ~/afl-libxml2-fuzz/libxml2-2.9.4
AFL_AUTORESUME=1 AFL_SKIP_CPUFREQ=1 AFL_I_DONT_CARE_ABOUT_MISSING_CRASHES=1 \
afl-fuzz -m none -i ~/afl-libxml2-fuzz/seeds_min -o ~/afl-libxml2-fuzz/afl_out \
  -s 234 -x ~/afl-libxml2-fuzz/dictionaries/xml.dict -S slave1 -- \
  ./xmllint --memory --noenc --nocdata --dtdattr --loaddtd --valid --xinclude @@
DOC_EOF

cat > scripts/triage.sh << 'DOC_EOF'
#!/bin/bash
XMLLINT=~/afl-libxml2-fuzz/libxml2-2.9.4/xmllint
for CRASH_DIR in ~/afl-libxml2-fuzz/afl_out/master/crashes ~/afl-libxml2-fuzz/afl_out/slave1/crashes; do
  for f in "$CRASH_DIR"/id:*; do
    [ -e "$f" ] || continue
    echo "=== $(basename "$f") ==="
    ASAN_OPTIONS=detect_leaks=0 "$XMLLINT" --memory --noenc --nocdata \
      --dtdattr --loaddtd --valid --xinclude "$f" 2>&1 \
      | grep -E 'ERROR: AddressSanitizer|#[0-9] ' | head -8
  done
done
DOC_EOF

chmod +x scripts/*.sh

cat > crashes_triage/README.md << 'DOC_EOF'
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
DOC_EOF

git add -A
git add -f crashes_triage/asan_poc.log crashes_triage/tmin.log 2>/dev/null
git commit -m "clean up repo" || true
git push
