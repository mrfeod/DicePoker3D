#include <jni.h>
#include <sys/time.h>
#include <time.h>
#include <android/log.h>
#include <stdint.h>
#include <stdio.h>

int   gAppAlive   = 1;

static int  sDemoStopped  = 0;
static int  sTimeOffsetInit = 0;

int textures_link[48];
int Music = 1;
int Sound = 1;
int Locale = 1;

void
Java_com_LongIntStudio_DicePokerPremium_DemoRenderer_nativeInit( JNIEnv*  env, jobject  thiz, jint depth )
{
    importGLInit();
	main();
    gAppAlive    = 1;
    sDemoStopped = 0;
    sTimeOffsetInit = 0;
}

void
Java_com_LongIntStudio_DicePokerPremium_DemoRenderer_putTexId( JNIEnv*  env, jobject  thiz, jint tex_num, jint tex_id)
{
	textures_link[tex_num] = tex_id;
}

void
Java_com_LongIntStudio_DicePokerPremium_DemoRenderer_nativeResize( JNIEnv*  env, jobject  thiz, jint w, jint h )
{
	SetSurfaceSize(w,h);
    __android_log_print(ANDROID_LOG_INFO, "SanAngeles", "resize w=%d h=%d", w, h);
}

void
Java_com_LongIntStudio_DicePokerPremium_DemoRenderer_nativeDone( JNIEnv*  env )
{
    //appDeinit();
    importGLDeinit();
}

void
Java_com_LongIntStudio_DicePokerPremium_DemoGLSurfaceView_nativeTouchStart( JNIEnv*  env, jobject  thiz, jint X, jint Y )
{
	key_down_manager(X, Y, 1);
}
void
Java_com_LongIntStudio_DicePokerPremium_DemoGLSurfaceView_nativeTouchEnd( JNIEnv*  env, jobject  thiz, jint X, jint Y )
{
	key_down_manager(X, Y, 0);
}

jint
Java_com_LongIntStudio_DicePokerPremium_WhiteActivity_nativeMusic( JNIEnv*  env, jobject  thiz )
{
		FILE * conf;		
		conf = fopen ("/data/data/com.LongIntStudio.DicePokerPremium/config" , "r");
		if (conf == NULL) 
		{
			Music = 1;
			Sound = 1;
			conf = fopen ("/data/data/com.LongIntStudio.DicePokerPremium/config" , "w");
			fprintf(conf, "%d %d", Music, Sound);
		}
		else
		{
			fscanf(conf, "%d %d", &Music, &Sound);
		}
		fclose(conf);
	return Music;
}

void
Java_com_LongIntStudio_DicePokerPremium_WhiteActivity_nativeLocale( JNIEnv*  env, jobject  thiz, jint locale )
{
	Locale = locale;
}

void
Java_com_LongIntStudio_DicePokerPremium_DemoRenderer_nativeRender( JNIEnv*  env )
{
	RenderFrame();
}
