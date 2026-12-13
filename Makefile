ifeq ($(SCHEME),rootless)
export THEOS_PACKAGE_SCHEME = rootless
endif

ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:15.0
INSTALL_TARGET_PROCESSES = SiriViewService SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SiriAI
SiriAI_FILES = Tweak.x SAIPrefs.m SAIAIClient.m SAIBridge.m
SiriAI_FRAMEWORKS = Foundation UIKit
SiriAI_CFLAGS = -fobjc-arc -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += siriaiprefs
include $(THEOS_MAKE_PATH)/aggregate.mk
