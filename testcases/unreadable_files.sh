#!/bin/sh
# Make sure files which can not be read are never treated as duplicates.

set -e
. "$(dirname "$0")/common_funcs.sh"

if [ "$(id -u)" -eq 0 ]; then
  # if running as root, file rights are not respected. drop the capabilities
  # for doing that (requires capsh from package libcap2-bin)
  MAYBEDROP="capsh --drop=CAP_DAC_OVERRIDE,CAP_DAC_READ_SEARCH -- -c"
  if ! $MAYBEDROP "$rdfind --version" >/dev/null; then
    dbgecho "can not run rdfind without root capabilities, skipping test"
    exit 0
  fi
else
  MAYBEDROP="/bin/sh -c"
fi

for checksumtype in $allchecksumtypes; do
  reset_teststate
  # different content, but the same size.
  echo "unreadable 1" >"$datadir/a"
  echo "unreadable 2" >"$datadir/b"
  chmod 000 "$datadir/a" "$datadir/b"
  # real duplicates should still be found.
  echo "duplicate" >"$datadir/c"
  echo "duplicate" >"$datadir/d"

  $MAYBEDROP "$rdfind -checksum $checksumtype -deleteduplicates true $datadir/"

  for f in a b; do
    if [ ! -e "$datadir/$f" ]; then
      dbgecho "file $f is missing, rdfind should not have removed it!"
      exit 1
    fi
  done
  if [ -e "$datadir/c" ] && [ -e "$datadir/d" ]; then
    dbgecho "expected one of the duplicates to be removed"
    exit 1
  fi
done

dbgecho "all is good in this test!"
