#!/bin/sh

. $TOPDIR/scripts/functions.sh

board=""
kernel=""
rootfs=""
dtb=""
aliases=""
outfile=""
err=""

while [ "$1" ]; do
	case "$1" in
	"--board")
		board="$2"
		shift
		shift
		continue
		;;
	"--kernel")
		kernel="$2"
		shift
		shift
		continue
		;;
	"--rootfs")
		rootfs="$2"
		shift
		shift
		continue
		;;
	"--dtb")
		dtb="$2"
		shift
		shift
		continue
		;;
	"--aliases")
		aliases="$2"
		shift
		shift
		continue
		;;
	*)
		if [ ! "$outfile" ]; then
			outfile=$1
			shift
			continue
		fi
		;;
	esac
done

if [ ! -n "$board" -o ! -r "$kernel" -a  ! -r "$rootfs" -o ! "$outfile" -o -n "$dtb" -a ! -r "$dtb" ]; then
	echo "syntax: $0 [--board boardname] [--kernel kernelimage] [--rootfs rootfs] [--dtb dtb] out"
	exit 1
fi

tmpdir="$( mktemp -d 2> /dev/null )"
if [ -z "$tmpdir" ]; then
	# try OSX signature
	tmpdir="$( mktemp -t 'ubitmp' -d )"
fi

if [ -z "$tmpdir" ]; then
	exit 1
fi

mkdir -p "${tmpdir}/sysupgrade-${board}"
echo "BOARD=${board}" > "${tmpdir}/sysupgrade-${board}/CONTROL"
if [ -n "${rootfs}" ]; then
	case "$( get_fs_type ${rootfs} )" in
	"squashfs")
		dd if="${rootfs}" of="${tmpdir}/sysupgrade-${board}/root" bs=1024 conv=sync
		;;
	*)
		cp "${rootfs}" "${tmpdir}/sysupgrade-${board}/root"
		;;
	esac
fi
[ -z "${kernel}" ] || cp "${kernel}" "${tmpdir}/sysupgrade-${board}/kernel"
[ -z "${dtb}" ] || cp "${dtb}" "${tmpdir}/sysupgrade-${board}/dtb"

mtime=""
if [ -n "$SOURCE_DATE_EPOCH" ]; then
	mtime="--mtime=@${SOURCE_DATE_EPOCH}"
fi

tar_entries="sysupgrade-${board}"
tar_opts=""
if [ -n "$aliases" ]; then
	tar_opts="--no-recursion"
	for entry in "${tmpdir}/sysupgrade-${board}"/*; do
		[ -e "$entry" ] && tar_entries="${tar_entries} sysupgrade-${board}/$(basename "$entry")"
	done
	for alias in $aliases; do
		alias="$(printf '%s' "$alias" | tr ',' '_')"
		[ -n "$alias" ] && [ "$alias" != "$board" ] || continue
		mkdir -p "${tmpdir}/sysupgrade-${alias}"
		echo "BOARD=${alias}" > "${tmpdir}/sysupgrade-${alias}/CONTROL"
		tar_entries="${tar_entries} sysupgrade-${alias}/CONTROL"
	done
fi

(cd "$tmpdir"; tar --sort=name --owner=0 --group=0 --numeric-owner ${tar_opts} -cvf sysupgrade.tar ${tar_entries} ${mtime})
err="$?"
if [ -e "$tmpdir/sysupgrade.tar" ]; then
	cp "$tmpdir/sysupgrade.tar" "$outfile"
else
	err=2
fi
rm -rf "$tmpdir"

exit $err
