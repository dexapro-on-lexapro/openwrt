PART_NAME=firmware
REQUIRE_IMAGE_METADATA=1

RAMFS_COPY_BIN='fw_printenv fw_setenv head cmp sha256sum tr mktemp'
RAMFS_COPY_DATA='/etc/fw_env.config /var/lock/fw_printenv.lock'

jiorouter_initial_setup() {
	[ "$(rootfs_type)" = "tmpfs" ] || return 0

	local mtdnum="$(find_mtd_index 0:APPSBLENV)"
	if [ ! "$mtdnum" ]; then
		echo "unable to find mtd partition 0:APPSBLENV"
		return 1
	fi

	echo "/dev/mtd$mtdnum 0x0 0x40000 0x20000" > /etc/fw_env.config

	# Set up U-Boot environment to boot OpenWrt
	fw_setenv mtdids 'nand0=nand0' || return 1
	fw_setenv mtdparts 'mtdparts=nand0:0xe100000@0x1700000(ubi)' || return 1
	fw_setenv bootcmd 'ubi part ubi; ubi read 0x44000000 kernel; bootm 0x44000000' || return 1
	fw_setenv bootargs 'console=ttyMSM0,115200n8 ubi.mtd=ubi root=/dev/ubiblock0_1 rootfstype=squashfs' || return 1
}

platform_check_image() {
	local board=$(board_name)

	case "$board" in
	linksys,ln6001)
		ln6001_preflight "$1" || {
			echo "LN6001 A/B preflight failed" >&2
			return 1
		}
		return 0
		;;
	jiorouter,ax6000-jidu6j11|\
	jiorouter,ax6000-jidu6111|\
	jiorouter,ax6000-jidu6411|\
	jiorouter,ax6000-jidu6611|\
	jiorouter,ax6000-jidu6711|\
	jiorouter,ax6000-jidu6811|\
	jiorouter,ax6000-jidu6911|\
	jiorouter,ax6000-jidu6j11-*)
		if nand_do_platform_check "$board" "$1" 2>/dev/null; then
			return 0
		fi
		local cmd="$(identify_if_gzip "$1")cat"
		local alias_ctrl="$($cmd < "$1" 2>/dev/null | tar tf - 2>/dev/null | grep -m 1 '^sysupgrade-jiorouter_ax6000-jidu6.*11/CONTROL$')"
		if [ -n "$alias_ctrl" ]; then
			nand_verify_tar_file "$1" "$cmd"
			return $?
		fi
		nand_do_platform_check "$board" "$1"
		return $?
		;;
	*)
		return 0
		;;
	esac
}

platform_do_upgrade() {
	case "$(board_name)" in
	jiorouter,ax6000-jidu6j11|\
	jiorouter,ax6000-jidu6111|\
	jiorouter,ax6000-jidu6411|\
	jiorouter,ax6000-jidu6611|\
	jiorouter,ax6000-jidu6711|\
	jiorouter,ax6000-jidu6811|\
	jiorouter,ax6000-jidu6911|\
	jiorouter,ax6000-jidu6j11-*)
		jiorouter_initial_setup || return 1
		CI_UBIPART="ubi"
		nand_do_upgrade "$1"
		;;
	8devices,kiwi-dvk)
		CI_KERNPART="0:HLOS"
		CI_ROOTPART="rootfs"
		emmc_do_upgrade "$1"
		;;
	askey,sbe1v1k)
		CI_KERNPART="0:HLOS"
		CI_ROOTPART="rootfs"
		CI_DATAPART="rootfs_data"
		emmc_do_upgrade "$1"
		;;
	linksys,ln6001)
		ln6001_do_upgrade "$1" || return 1
		;;
	*)
		default_do_upgrade "$1"
		;;
	esac
}

platform_copy_config() {
	case "$(board_name)" in
	8devices,kiwi-dvk|\
	askey,sbe1v1k)
		emmc_copy_config
		;;
	esac
}
