# 环境搭建

## 依赖

```bash
sudo apt update
sudo apt install -y build-essential clang llvm python3-dev python3-pip \
    git wget curl flex bison libglib2.0-dev libpixman-1-dev \
    automake autoconf libtool pkg-config libtool-bin
```

## AFL++ 4.05c

20.04 的 clang-10 编不了 stable（最低 LLVM 14），所以锁 4.05c。

```bash
cd ~
git clone --branch 4.05c --depth 1 https://github.com/AFLplusplus/AFLplusplus.git
cd AFLplusplus
make -j$(nproc) && sudo make install
```

验证看 banner：`afl-fuzz 2>&1 | head -3`，能打印版本号就行。注意 4.05c 没有 `-V` 版本号选项。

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
