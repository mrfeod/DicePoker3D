LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)

LOCAL_MODULE := whitenative

LOCAL_CFLAGS := -DANDROID_NDK \
                -DDISABLE_IMPORTGL

LOCAL_DEFAULT_CPP_EXTENSION := cpp

LOCAL_SRC_FILES := \
    importgl.c \
    pd_main.cpp \
	pd_render.cpp \
	pd_interface.cpp \
	pd_logic.cpp \
	pd_physic.cpp \
    app-android.c \
	w_Font.cpp \
	select.cpp \

LOCAL_LDLIBS := -lGLESv1_CM -ldl -llog -ltokamak -lstdc++ -lfreetype

include $(BUILD_SHARED_LIBRARY)
