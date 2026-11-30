#!/bin/sh
# Collect licence and notice files (STANDARD 9.1: BSD, MIT and Apache-2.0 require the notice in binary redistributions).
#   collect-notices.sh nuget <NuGet packages dir> <out dir>   every restored package; the .nuspec is kept because many
#                                                             packages declare their licence only there
#   collect-notices.sh npm <node_modules dir> <out dir>
set -euf
kind=${1:?nuget|npm}; src=${2:?source dir}; out=${3:?output dir}
case "${kind}" in
  nuget) depth="-mindepth 3 -maxdepth 3"; extra="-o -iname *.nuspec -o -iname third-party*";;
  npm) depth=""; extra="";;
  *) echo "collect-notices: unknown kind ${kind}" >&2; exit 1;;
esac
mkdir -p "${out}"
# shellcheck disable=SC2086
find "${src}" ${depth} -type f \( -iname 'license*' -o -iname 'licence*' -o -iname 'notice*' -o -iname 'copying*' ${extra} \) > /tmp/notice-list
while IFS= read -r f; do
  install -D -m 0444 "${f}" "${out}/${f#"${src}"/}"
done < /tmp/notice-list
n=$(find "${out}" -type f | wc -l)
[ "${n}" -gt 0 ] || { echo "collect-notices: no ${kind} notices found under ${src}" >&2; exit 1; }
echo "collect-notices: ${n} ${kind} files"
