#!/bin/bash -eu
# Copyright 2026 The Mergo Authors
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
################################################################################

# The native builder needs one package per directory. Keep external tests
# with their helpers, importing Mergo through its public API.
mkdir external
echo 'package external' > external/doc.go
for file in *_test.go; do
  if grep -q '^package mergo_test$' "$file"; then
    mv "$file" external/
    sed -i 's/^package mergo_test$/package external/' "external/$file"
  fi
done

go get github.com/AdamKorcz/go-118-fuzz-build/testing@v0.0.0-20250911191804-fc5dc53b9db8

# libFuzzer does not import f.Add calls. Convert representative Go seeds.
build_target() {
  local pkg=$1 target=$2
  shift 2
  compile_native_go_fuzzer_v2 "$pkg" "$target" "$target"
  test -x "$OUT/$target"
  local seeds i=0
  seeds=$(mktemp -d)
  for input in "$@"; do
    printf 'go test fuzz v1\n%s\n' "$input" > "$seeds/$i"
    i=$((i + 1))
  done
  # Keep the temporary zip on the same filesystem as the output volume.
  local tmp
  tmp=$(mktemp -d "$OUT/tmp.XXXXXXXX")
  TMPDIR="$tmp" addStdLibCorpusToFuzzer -dir "$seeds" -fuzzer_name "$target"
  rmdir "$tmp"
}

build_target dario.cat/mergo FuzzTypedSlice $'[]byte("ab")\nbool(true)'
build_target dario.cat/mergo FuzzNestedMaps $'[]byte("abcd")\nuint8(7)'
build_target dario.cat/mergo FuzzCycles $'uint8(2)\nuint8(3)\nbool(true)'
build_target dario.cat/mergo FuzzMapEmpty110 $'[]byte("a")\n[]byte("")\nuint8(1)'
build_target dario.cat/mergo FuzzMapPairTracking \
  $'uint8(22)\nuint8(2)\nbool(true)' \
  $'uint8(23)\nuint8(1)\nbool(false)' \
  $'uint8(63)\nuint8(3)\nbool(true)'
build_target dario.cat/mergo FuzzMergeOptions $'[]byte("a")\n[]byte("b")\nuint8(31)'
build_target dario.cat/mergo/external FuzzMapSliceDeepCopyOverlap $'uint8(1)\nuint8(1)'
build_target dario.cat/mergo/external FuzzMapSliceTransformerSource $'string("one")\nbool(false)'
