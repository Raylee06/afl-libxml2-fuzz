#!/bin/bash
cd ~/afl-libxml2-fuzz/libxml2-2.9.4
AFL_AUTORESUME=1 AFL_SKIP_CPUFREQ=1 AFL_I_DONT_CARE_ABOUT_MISSING_CRASHES=1 \
afl-fuzz -m none -i ~/afl-libxml2-fuzz/seeds_min -o ~/afl-libxml2-fuzz/afl_out \
  -s 123 -x ~/afl-libxml2-fuzz/dictionaries/xml.dict -D -M master -- \
  ./xmllint --memory --noenc --nocdata --dtdattr --loaddtd --valid --xinclude @@
