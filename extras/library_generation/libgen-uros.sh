#!/bin/bash

# Notes to developers:
# 1. platform_info() specifies files and locations within micro_ros_arduino for supported platforms.
# 2. compiler_check_in_package() uses pattern matching to locate appropriate compilers.
# 3. platform_autoscan() adds in platforms according to compilers found.
# 4. If adding platforms, don't forget to update the list(s) in usage_long() and usage_list().

# Defaults
SCAN_ONLY=NO        # End script after system scan
SCAN_AUTO=YES       # If no platforms are specified, add all with suitable compilers
VERBOSE=NO          # Show more results from compiler search
platform_include=() # Array of platforms to include in build
platform_exclude=() # Array of platforms to exclude from build (if auto-scanning)

# Default locations
UROS_DIR=$HOME/microros_ws
PROJECT_DIR=$UROS_DIR/micro_ros_arduino
ARDUINO_IDE_PACKAGES=$HOME/.arduino15/packages

usage_short()
{
    echo "usage: libgen-uros.sh [[[[-p <platform>]* | [-x <platform>]*] [-v] [-s] [--microros_ws_dir=<dir>] [--micro_ros_arduino_dir=<dir>] [--arduino_packages_dir=<dir>]] | [-h]]"
}

usage_long()
{
    cat <<EOF
usage: libgen-uros.sh [options]
Build micro_ros_arduino without docker, using Arduino IDE compilers.

Options:
  -h, --help                 Display this help then exit.
  -l, --list                 List supported platforms with version details.
  -s, --scan                 Scan for compilers and supported platforms, but
                             do not proceed.
  -v, --verbose              Display additional results in compiler search.
  -x <platform>              Omit <platform> if auto-scanning (i.e., no -p).
  -p <platform>              Add <platform> to list of build targets.
        Supported platforms: opencr1, cortex_m0, cortex_m3, portenta-m7,
                             stm32-f4, stm32-f7, uno-r4-wifi,
                             teensy32, teensy35, teensy36, teensy4,
                             esp32, esp32s3, esp32s3-nano.
      --microros_ws_dir=<dir>
                             Specify micro-ROS workspace location
                             [~/microros_ws].
      --micro_ros_arduino_dir=<dir>
                             Specify micro_ros_arduino source location
                             [~/microros_ws/micro_ros_arduino].
      --arduino_packages_dir=<dir>
                             Specify location of Arduino IDE board-support
                             packages [~/.arduino15/packages].

The official way to build micro_ros_arduino is to use docker images that
provide the specific compiler versions for the supported platforms. However,
that limits the developer to using specific versions of the Arduino IDE
board packages.

libgen-uros.sh is a reworking of library-generation.sh designed to make it
easier to add new and maintain existing platforms.
EOF
}

usage_list()
{
    cat <<EOF
Platform      Ref  Arduino IDE Board            Board Package                                 Suggested Version
------------  ---  ---------------------------  --------------------------------------------  -----------------
esp32              ESP32 Dev Module             'esp32' by Espressif Systems                  3.3.12
esp32s3            ESP32S3 Dev Module           'esp32' by Espressif Systems                  3.3.12
esp32s3-nano       Arduino Nano ESP32           'Arduino ESP32 Boards' by Arduino             2.0.18-arduino.5
cortex_m0          Arduino Nano RP2040 Connect  'Arduino Mbed OS Nano Boards' by Arduino      4.6.0
cortex_m3          Arduino Due                  'Arduino SAM Boards (...)' by Arduino         1.6.12
stm32-f4      [1]  Generic STM32F4 series       'STM MCU based boards' by STMicroelectronics  3.1.0
stm32-f7      [1]  Generic STM32F7 series       'STM MCU based boards' by STMicroelectronics  3.1.0
opencr1       [2]  OpenCR Board                 'OpenCR' by ROBOTIS                           1.5.3
portenta-m7        Arduino Portenta H7          'Arduino Mbed OS Portenta Boards' by Arduino  4.6.0
teensy32      [3]  Teensy 3.2 / 3.1             'Teensy (...)' by Paul Stoffregen             1.62
teensy35      [3]  Teensy 3.5                   'Teensy (...)' by Paul Stoffregen             1.62
teensy36      [3]  Teensy 3.6                   'Teensy (...)' by Paul Stoffregen             1.62
teensy4       [3]  Teensy 4                     'Teensy (...)' by Paul Stoffregen             1.62
uno-r4-wifi        Arduino UNO R4 WiFi          'Arduino UNO R4 Boards' by Arduino            1.6.0

[1] https://github.com/stm32duino/BoardManagerFiles/raw/main/package_stmicroelectronics_index.json
[2] https://raw.githubusercontent.com/ROBOTIS-GIT/OpenCR/master/arduino/opencr_release/package_opencr_index.json
[3] https://www.pjrc.com/teensy/package_teensy_index.json

Note:
- Platform cortex_m4 deprecated; use stm32-f4.
- Platform kakutef7-m7 deprecated; use stm32-f7.
- Arduino Nano RP2040 Connect requires library 'WiFiNINA' (plus dependencies) by Arduino; tested using v2.1.1.
- Arduino IDE 2.3.10 switches to Arduino CLI 1.5.1, which has a bug in constructing precompiled directory names.

Other build-testing on Ubuntu 24.04 with ROS2 Jazzy and/or Kilted:

Platforms               Board Package and Version                                     Compiler/Toolset
----------------------  ------------------------------------------------------------  -------------------------
esp32s3-nano            'Arduino ESP32 Boards' by Arduino (2.0.18-arduino.5)          gcc (esp32s3)  8.4 (2018)
esp32                   'esp32' by Espressif Systems (2.0.2)                          gcc (esp32)    8.4 (2018)
esp32                   'esp32' by Espressif Systems (3.3.12)                         gcc (esp32)   14.2 (2024)
esp32s3                 'esp32' by Espressif Systems (3.3.12)                         gcc (esp32s3) 14.2 (2024)
teensy32 /35 /36 /4     'Teensy (...)' by Paul Stoffregen (1.58.2)                    gcc (arm)     11.3 (2021)
teensy32 /35 /36 /4     'Teensy (...)' by Paul Stoffregen (1.62) [4]                  gcc (arm)     15.2 (2025)
opencr1                 'OpenCR' by ROBOTIS (1.5.3)                                   gcc (arm)      5.4 (2016)
cortex_m0, portenta-m7  'Arduino SAMD Boards (...)' by Arduino (1.8.14)               gcc (arm)      7.2 (2017)
cortex_m0, portenta-m7  'Arduino Mbed OS Portenta Boards' by Arduino (4.6.0)          gcc (arm)      7.2 (2017)
cortex_m0, portenta-m7  'Arduino Mbed OS Nano Boards' by Arduino (4.6.0) [5]          gcc (arm)      7.2 (2017)
cortex_m3               'Arduino SAM Boards (...)' by Arduino (1.6.12)                gcc (arm)      4.8 (2014)
stm32-f4, stm32-f7      'STM MCU based boards' by STMicroelectronics (2.0.0 [6])      gcc (arm)      9.3 (2020)
stm32-f4, stm32-f7      'Proffieboard' by Fredrik Hubinette (3.6 [7]) [8]             gcc (arm)      9.3 (2020)

[4] Need to add compiler flag: -Wno-error=implicit-function-declaration
[5] Includes Arduino Nano RP2040 Connect.
[6] Version 2.0.0 is currently the oldest version supported by Arduino IDE. (v3.1.0 uses gcc 14.2.1.)
[7] Version 3.6 is an old version. (v4.6 uses gcc 14.2.) Proffieboard uses the STM32L4.
[8] https://profezzorn.github.io/arduino-proffieboard/package_proffieboard_index.json
EOF
}

# Check to see file exists and can be accessed; end script if not
confirm_file()
{
    if [[ ! -r "$1" ]]; then
        echo "*** Error: Unable to read $1."
        exit 1
    elif [[ ! -f "$1" ]]; then
        echo "*** Error: Expected $1 to be a file."
        exit 1
    fi
}

# Check to see directory exists and can be accessed; end script if not
confirm_dir()
{
    if pushd $1 > /dev/null 2>&1
    then
        popd > /dev/null
    else
        echo "*** Error: No such directory (or permissions problem)."
        exit 1
    fi
}

# Check to see target platform is recognised and supported
platform_info()
{
    info_description=
    info_subdir=
    info_cmake=
    info_cmeta=
    toolset=
    if [[ -z $1 ]]; then
        usage_short
        exit 1
    fi
    case $1 in
        opencr1)
            info_description="OpenCR"
            info_subdir=cortex-m7/fpv5-sp-d16-softfp
            info_cmake=opencr_toolchain.cmake
            info_cmeta=colcon.meta
            toolset=$prefix_arm_5_4_2016
            ;;
        cortex_m0)
            info_description="Arduino Nano RP2040 Connect"
            info_subdir=cortex-m0plus
            info_cmake=cortex_m0_toolchain.cmake
            info_cmeta=colcon_verylowmem.meta
            toolset=$prefix_arm_7_2_2017
            ;;
        portenta-m7)
            info_description="Arduino Portenta H7"
            info_subdir=cortex-m7/fpv5-d16-softfp
            info_cmake=portenta-m7_toolchain.cmake
            info_cmeta=colcon.meta
            toolset=$prefix_arm_7_2_2017
            ;;
        cortex_m3)
            info_description="Arduino Due"
            info_subdir=cortex-m3
            info_cmake=cortex_m3_toolchain.cmake
            info_cmeta=colcon_lowmem.meta
            toolset=$prefix_arm_4_8_2014
            ;;
        cortex_m4)
            echo "*** Error: Platform cortex_m4 deprecated; use stm32-f4."
            exit 1
            ;;
        stm32-f4)
            info_description="Generic STM32F4"
            info_subdir=cortex-m4/fpv4-sp-d16-hard
            info_cmake=stm32-f4_toolchain.cmake
            info_cmeta=colcon_lowmem.meta
            if [[ ! -z "$prefix_stm_14_2_2024" ]]; then
                toolset=$prefix_stm_14_2_2024
            elif [[ ! -z "$prefix_stm_9_3_2020" ]]; then
                toolset=$prefix_stm_9_3_2020
            elif [[ ! -z "$prefix_prf_9_3_2020" ]]; then
                toolset=$prefix_prf_9_3_2020
            fi
            ;;
        uno-r4-wifi)
            info_description="Arduino UNO R4 WiFi"
            info_subdir=cortex-m4/fpv4-sp-d16-hard
            info_cmake=uno-r4-wifi_toolchain.cmake
            info_cmeta=colcon_lowmem.meta
            toolset=$prefix_arm_7_2_2017
            ;;
        kakutef7-m7)
            echo "Platform kakutef7-m7 deprecated; use stm32-f7."
            exit 1
            ;;
        stm32-f7)
            info_description="Generic STM32F7"
            info_subdir=cortex-m7/fpv5-sp-d16-hard
            info_cmake=stm32-f7_toolchain.cmake
            info_cmeta=colcon.meta
            if [[ ! -z "$prefix_stm_14_2_2024" ]]; then
                toolset=$prefix_stm_14_2_2024
            elif [[ ! -z "$prefix_stm_9_3_2020" ]]; then
                toolset=$prefix_stm_9_3_2020
            elif [[ ! -z "$prefix_prf_9_3_2020" ]]; then
                toolset=$prefix_prf_9_3_2020
            fi
            ;;
        teensy32)
            info_description="Teensy 3.2"
            info_subdir=mk20dx256
            info_cmake=teensy32_toolchain.cmake
            info_cmeta=colcon_lowmem.meta
            if [[ ! -z "$prefix_arm_11_3_2021" ]]; then
                toolset=$prefix_arm_11_3_2021
            elif [[ ! -z "$prefix_arm_15_2_2025" ]]; then
                toolset=$prefix_arm_15_2_2025
            fi
            ;;
        teensy35)
            info_description="Teensy 3.5"
            info_subdir=mk64fx512/fpv4-sp-d16-hard
            info_cmake=teensy35_toolchain.cmake
            info_cmeta=colcon_lowmem.meta
            if [[ ! -z "$prefix_arm_11_3_2021" ]]; then
                toolset=$prefix_arm_11_3_2021
            elif [[ ! -z "$prefix_arm_15_2_2025" ]]; then
                toolset=$prefix_arm_15_2_2025
            fi
            ;;
        teensy36)
            info_description="Teensy 3.6"
            info_subdir=mk66fx1m0/fpv4-sp-d16-hard
            info_cmake=teensy35_toolchain.cmake
            info_cmeta=colcon_lowmem.meta
            if [[ ! -z "$prefix_arm_11_3_2021" ]]; then
                toolset=$prefix_arm_11_3_2021
            elif [[ ! -z "$prefix_arm_15_2_2025" ]]; then
                toolset=$prefix_arm_15_2_2025
            fi
            ;;
        teensy4)
            info_description="Teensy 4"
            info_subdir=imxrt1062/fpv5-d16-hard
            info_cmake=teensy4_toolchain.cmake
            info_cmeta=colcon.meta
            if [[ ! -z "$prefix_arm_11_3_2021" ]]; then
                toolset=$prefix_arm_11_3_2021
            elif [[ ! -z "$prefix_arm_15_2_2025" ]]; then
                toolset=$prefix_arm_15_2_2025
            fi
            ;;
        esp32)
            info_description="ESP32 Dev Module"
            info_subdir=esp32
            info_cmeta=colcon.meta
            if [[ ! -z "$prefix_esp32_14_2_2024" ]]; then
                toolset=$prefix_esp32_14_2_2024
                info_cmake=esp32_v14_toolchain.cmake
            elif [[ ! -z "$prefix_esp32_8_4_2018" ]]; then
                toolset=$prefix_esp32_8_4_2018
                info_cmake=esp32_toolchain.cmake
            fi
            ;;
        esp32s3)
            info_description="ESP32S3 Dev Module"
            info_subdir=esp32s3
            info_cmake=esp32s3_v14_toolchain.cmake
            info_cmeta=colcon.meta 
            toolset=$prefix_esp32s3_14_2_2024
            ;;
        esp32s3-nano)
            info_description="Arduino Nano ESP32"
            info_subdir=esp32s3
            info_cmake=esp32s3-nano_toolchain.cmake
            info_cmeta=colcon.meta 
            toolset=$prefix_esp32s3_8_4_2018
            ;;
        *)
            echo "*** Error: '$1' is not a recognised platform for a target build."
            exit 1
    esac
}

# Parse command line
while [ "$1" != "" ]; do
    case $1 in
        --microros_ws_dir=*)
            UROS_DIR="${1#*=}"
            ;;
        --micro_ros_arduino_dir=*)
            PROJECT_DIR="${1#*=}"
            ;;
        --arduino_packages_dir=*)
            ARDUINO_IDE_PACKAGES="${1#*=}"
            ;;
        -p)
            shift
            platform_info $1
            if [[ ! " ${platform_include[@]} " =~ " $1 " ]]; then
                platform_include+=($1)
            fi
            SCAN_AUTO=NO
            ;;
        -x)
            shift
            platform_info $1
            platform_exclude+=($1)
            ;;
        -s|--scan)
            SCAN_ONLY=YES
            ;;
        -v|--verbose)
            VERBOSE=YES
            ;;
        -h|--help)
            usage_long
            exit
            ;;
        -l|--list)
            usage_list
            exit
            ;;
        -*|--*)
            echo "Unrecognised option $1"
            usage_short
            exit 1
            ;;
        *)
            echo "Unexpected: $1"
            usage_short
            exit 1
    esac
    shift
done

if [[ -z "$ROS_DISTRO" ]]; then
    echo "*** Error: Environment is not set up for ROS2 and micro-ROS"
    exit 1
else
    echo "=== ROS2 Environment: $ROS_DISTRO"
fi

echo "=== Locations:"
echo "    micro-ROS workspace: $UROS_DIR"
confirm_dir $UROS_DIR
echo "    micro_ros_arduino source: $PROJECT_DIR"
confirm_dir $PROJECT_DIR
echo "    Arduino IDE board-support packages: $ARDUINO_IDE_PACKAGES"
confirm_dir $ARDUINO_IDE_PACKAGES
echo ""

if pushd $UROS_DIR/firmware > /dev/null 2>&1
then
    if pushd mcu_ws > /dev/null 2>&1
    then
        echo "*** Warning: $UROS_DIR/firmware exists; it may be best to move/delete the firmware directory."
        echo ""
        popd > /dev/null
    else
        echo "*** Error: $UROS_DIR/firmware exists but has no mcu_ws subtree; please move/delete the firmware directory."
        exit 1
    fi
    popd > /dev/null
fi

echo "=== Searching for compilers ==="
echo ""

compiler_check_in_package() # <name string> <package> <pattern to match> <suffix to matched pattern>
{
    compiler=
    compiler_base_path=

    package_dir=$ARDUINO_IDE_PACKAGES/$2

    if [[ ! -d "$package_dir" ]]; then
        if [ "$VERBOSE" = "YES" ]; then
            echo "Package $2 not found."
        fi
    else
        if [ "$VERBOSE" = "YES" ]; then
            echo "Searching for '$1' in $2 using pattern '$3'"
            find $package_dir -name "$3" -print
        fi
        compiler_base_paths=( $(find $package_dir -name "$3") )

        for item in "${compiler_base_paths[@]}"; do
            if [ "$VERBOSE" = "YES" ]; then
                echo "  checking path: $item"
            fi
            compiler_base_path=$item$4
            compiler="$compiler_base_path"gcc
            if [[ -x $compiler ]]; then
                echo "=== Found $1 at $compiler"
                if [ "$VERBOSE" = "YES" ]; then
                    $compiler --version
                fi
                break
            else
                compiler=
                compiler_base_path=
            fi
        done
    fi
}

compiler_check_in_package "gcc (arm)  4.8 (2014)" "arduino" "*4?8*-2014q1*" /bin/arm-none-eabi-
prefix_arm_4_8_2014=$compiler_base_path

compiler_check_in_package "gcc (arm)  5.4 (2016)" "OpenCR" "5?4*2016q2" /bin/arm-none-eabi-
prefix_arm_5_4_2016=$compiler_base_path

compiler_check_in_package "gcc (arm)  7.2 (2017)" "arduino" "*7-2017*q4*" /bin/arm-none-eabi-
prefix_arm_7_2_2017=$compiler_base_path

compiler_check_in_package "gcc (arm)  9.3 (2020)" "proffieboard" "9-2020-q2-update" /bin/arm-none-eabi-
prefix_prf_9_3_2020=$compiler_base_path

compiler_check_in_package "gcc (arm)  9.3 (2020)" "STMicroelectronics" "9.3.*" /bin/arm-none-eabi-
prefix_stm_9_3_2020=$compiler_base_path

compiler_check_in_package "gcc (arm) 14.2 (2024)" "STMicroelectronics" "14.2.*" /bin/arm-none-eabi-
prefix_stm_14_2_2024=$compiler_base_path

compiler_check_in_package "gcc (arm) 11.3 (2021)" "teensy" "11.3.*" /arm/bin/arm-none-eabi-
prefix_arm_11_3_2021=$compiler_base_path

compiler_check_in_package "gcc (arm) 15.2 (2025)" "teensy" "15.2.*" /arm/bin/arm-none-eabi-
prefix_arm_15_2_2025=$compiler_base_path

compiler_check_in_package "gcc (esp32) 8.4 (2018)" "esp32" "xtensa-esp32-elf-gcc" /gcc8_4_0-esp-2021r2/bin/xtensa-esp32-elf-
prefix_esp32_8_4_2018=$compiler_base_path

compiler_check_in_package "gcc (esp32) 14.2 (2024)" "esp32" "esp-x32" /2601/bin/xtensa-esp32-elf-
prefix_esp32_14_2_2024=$compiler_base_path

compiler_check_in_package "gcc (esp32s3)  8.4 (2018)" "esp32" "2021r2-p5" /bin/xtensa-esp32s3-elf-
prefix_esp32s3_8_4_2018=$compiler_base_path

compiler_check_in_package "gcc (esp32s3) 14.2 (2024)" "esp32" "esp-x32" /2601/bin/xtensa-esp32s3-elf-
prefix_esp32s3_14_2_2024=$compiler_base_path

platform_add_if_supported()
{
    platform_info $1
    if [[ " ${platform_exclude[@]} " =~ " $1 " ]]; then
        echo "  * skip build target for $1: $info_description"
    elif [[ ! -z "$toolset" ]]; then
        echo "  adding build target for $1: $info_description"
        platform_include+=("$1")
    fi
}

if [ "$SCAN_AUTO" = "YES" ]; then
    echo ""
    echo "=== Auto-adding build targets:"

    platform_add_if_supported "esp32"
    platform_add_if_supported "esp32s3"
    platform_add_if_supported "esp32s3-nano"
    platform_add_if_supported "cortex_m0"
    platform_add_if_supported "cortex_m3"
    platform_add_if_supported "opencr1"
    platform_add_if_supported "portenta-m7"
    platform_add_if_supported "stm32-f4"
    platform_add_if_supported "stm32-f7"
    platform_add_if_supported "teensy32"
    platform_add_if_supported "teensy35"
    platform_add_if_supported "teensy36"
    platform_add_if_supported "teensy4"
    platform_add_if_supported "uno-r4-wifi"
else
    echo ""
    echo "=== Checking requirements for requested platforms:"
    for i in "${platform_include[@]}"; do
        platform_info $i
        if [[ ! -z "$toolset" ]]; then
            echo "  OK - $i: $info_description"
        else
            echo "*** Error: $i ($info_description): No appropriate toolset found."
        fi
    done
fi

if [[ " ${platform_include[@]} " =~ " esp32s3 " ]]; then
    if [[ " ${platform_include[@]} " =~ " esp32s3-nano " ]]; then
        echo "*** Error: Unable to build platforms esp32s3 and esp32s3-nano simultaneously (library naming conflict)."
        exit 1
    fi
fi

if [[ " ${platform_include[@]} " =~ " stm32-f4 " ]]; then
    if [[ " ${platform_include[@]} " =~ " uno-r4-wifi " ]]; then
        echo "*** Error: Unable to build platforms stm32-f4 and uno-r4-wifi simultaneously (library naming conflict)."
        exit 1
    fi
fi

if [ "$SCAN_ONLY" = "YES" ]; then
    echo ""
    echo "=== Done."
    exit
fi

echo ""
echo "=== Setup for firmware library generation ==="
echo ""

cd $UROS_DIR

ros2 run micro_ros_setup create_firmware_ws.sh generate_lib
confirm_dir firmware/mcu_ws

echo ""
echo "=== Adding extra packages ==="
echo ""

pushd firmware/mcu_ws > /dev/null

    if [[ -d ros2/tf2_msgs ]]; then
        echo "*** Warning: Using existing ros2/tf2_msgs"
        echo ""
    else
        # Workaround: Copy just tf2_msgs
        git clone -b $ROS_DISTRO https://github.com/ros2/geometry2
        cp -R geometry2/tf2_msgs ros2/
        rm -rf geometry2
    fi

    # Import user defined packages
    mkdir -p extra_packages
    pushd extra_packages > /dev/null
        cp -R $PROJECT_DIR/extras/library_generation/extra_packages/* .
        vcs import --input extra_packages.repos
    popd > /dev/null

popd > /dev/null

echo ""
echo "=== Removing old build-target files from: $PROJECT_DIR/src ==="
echo ""

find $PROJECT_DIR/src/ ! -name micro_ros_arduino.h ! -name *.c ! -name *.cpp ! -name *.c.in -delete

platform_build() # <platform>
{
    platform_info $1

    platform_cmake=$PROJECT_DIR/extras/library_generation/$info_cmake
    platform_cmeta=$PROJECT_DIR/extras/library_generation/$info_cmeta

    platform_install_subdir=$PROJECT_DIR/src/$info_subdir

    echo ""
    echo "=== Build for $info_description ==="
    echo ""
    echo "tools:  $toolset"
    echo "cmake:  $platform_cmake"
    echo "cmeta:  $platform_cmeta"
    echo "subdir: $platform_install_subdir"
    echo ""

    confirm_file $platform_cmake
    confirm_file $platform_cmeta

    rm -rf firmware/build

    export TOOLCHAIN_PREFIX=$toolset
    ros2 run micro_ros_setup build_firmware.sh $platform_cmake $platform_cmeta

    find firmware/build/include/ -name "*.c"  -delete
    cp -R firmware/build/include/* $PROJECT_DIR/src/

    mkdir -p $platform_install_subdir
    cp -R firmware/build/libmicroros.a $platform_install_subdir/libmicroros.a
}

platform_copylib() # <from> <to>
{
    platform_info $1
    source_install_subdir=$PROJECT_DIR/src/$info_subdir
    platform_info $2
    target_install_subdir=$PROJECT_DIR/src/$info_subdir

    echo ""
    echo "=== Copying library from $1 to $2 ==="
    echo "source: $source_install_subdir"
    echo "target: $target_install_subdir"
    echo ""

    mkdir -p $target_install_subdir
    cp -R $source_install_subdir/libmicroros.a $target_install_subdir/libmicroros.a
}

platform_copy_teensy35=NO
if [[ " ${platform_include[@]} " =~ " teensy36 " ]]; then
    if [[ " ${platform_include[@]} " =~ " teensy35 " ]]; then
        platform_copy_teensy35=YES
    fi
fi

for i in "${platform_include[@]}"; do
    if [ "$i" = "teensy36" -a "$platform_copy_teensy35" = "YES" ]; then
        echo ""
        echo "=== (skipping teensy36; will copy later) ==="
        continue
    fi

    platform_build $i
done

if [ "$platform_copy_teensy35" = "YES" ]; then
    platform_copylib teensy35 teensy36
fi

echo ""
echo "=== Fix include paths ==="
echo ""

pushd firmware/mcu_ws > /dev/null
    INCLUDE_ROS2_PACKAGES=$(colcon list | awk '{print $1}' | awk -v d=" " '{s=(NR==1?s:s d)$0}END{print s}')
popd > /dev/null

for var in ${INCLUDE_ROS2_PACKAGES}; do
    rsync -r $PROJECT_DIR/src/${var}/${var}/* $PROJECT_DIR/src/${var}/ > /dev/null 2>&1
    rm -rf $PROJECT_DIR/src/${var}/${var}/ > /dev/null 2>&1
done

echo ""
echo "=== Generate extra files ==="
echo ""

find firmware/mcu_ws/ros2 \( -name "*.srv" -o -name "*.msg" -o -name "*.action" \) | awk -F"/" '{print $(NF-2)"/"$NF}' > $PROJECT_DIR/available_ros2_types
find firmware/mcu_ws/extra_packages \( -name "*.srv" -o -name "*.msg" -o -name "*.action" \) | awk -F"/" '{print $(NF-2)"/"$NF}' >> $PROJECT_DIR/available_ros2_types
# sort it so that the result order is reproducible
sort -o $PROJECT_DIR/available_ros2_types $PROJECT_DIR/available_ros2_types

cd firmware
echo "" > $PROJECT_DIR/built_packages
for f in $(find $(pwd) -name .git -type d); do pushd $f > /dev/null; echo $(git config --get remote.origin.url) $(git rev-parse HEAD) >> $PROJECT_DIR/built_packages; popd > /dev/null; done;
# sort it so that the result order is reproducible
sort -o $PROJECT_DIR/built_packages $PROJECT_DIR/built_packages

echo ""
echo "=== Fix permissions ==="
echo ""

chmod -R 755 .

echo ""
echo "=== Summary ==="
echo ""

platform_build_check()
{
    platform_info $1
    platform_subdir=$PROJECT_DIR/src/$info_subdir
    if [[ -f $platform_subdir/libmicroros.a ]]; then
        echo "$1 - $info_description: $platform_subdir/libmicroros.a"
    else
        echo "$1 - $info_description: Build failed"
    fi
}

for i in "${platform_include[@]}"; do
    platform_build_check $i
done

echo ""
echo "=== Some Final Reminders ==="
echo ""

echo "1. If building micro-ROS applications for the Arduino Due or for the Teensy, you will need to patch the relevant platform.txt."
echo "2. Arduino IDE 2.3.10 switched to Arduino CLI 1.5.1, which introduced a bug affecting discovery of precompiled libraries; should be fixed in CLI 1.6.2."
