package com.LongIntStudio.DicePokerPremium;

import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

import android.app.Activity;
import android.content.Context;
import android.content.res.AssetManager;
import android.media.MediaPlayer;
import android.opengl.GLSurfaceView;
import android.os.Bundle;
import android.util.DisplayMetrics;
import android.util.Log;
import android.view.MotionEvent;
import android.view.WindowManager;
import android.view.Window;
import android.widget.FrameLayout;
import android.widget.LinearLayout;

import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.lang.String;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.opengl.GLUtils;

import com.LongIntStudio.DicePokerPremium.R;
import com.google.ads.AdView;

import java.io.IOException;
import java.util.Locale;

public class WhiteActivity extends Activity {
	public static MediaPlayer mediaPlayer;
	public static AdView adView;
	public static int Width, Height;
	public static int offset = 0;
		
    @Override
    protected void onCreate(Bundle savedInstanceState) {
    	
        DisplayMetrics metrics = new DisplayMetrics();
        getWindowManager().getDefaultDisplay().getMetrics(metrics);
        Width = metrics.widthPixels;
        Height = metrics.heightPixels;
    	
    	CopyAssets(); 
    	
    	if( Locale.getDefault().getISO3Language().equals("rus")|| 
    		Locale.getDefault().getISO3Language().equals("ukr") ||
    		Locale.getDefault().getISO3Language().equals("bel") )
    			nativeLocale(1);
    	else 
    			nativeLocale(0);

        Context appContext = getApplicationContext();
        mediaPlayer = MediaPlayer.create(appContext,R.raw.back_sound);
        mediaPlayer.setLooping(true);
        try {
			mediaPlayer.prepare();
		} catch (IllegalStateException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		} catch (IOException e) {
			// TODO Auto-generated catch block
			e.printStackTrace();
		}
    	WhiteActivity.mediaPlayer.setVolume(0.0f,0.0f);
    	WhiteActivity.mediaPlayer.start();
    	WhiteActivity.mediaPlayer.pause();
    	WhiteActivity.mediaPlayer.setVolume(1.0f,1.0f);
        
        
        super.onCreate(savedInstanceState);
        mGLView = new DemoGLSurfaceView(this);
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN,
                WindowManager.LayoutParams.FLAG_FULLSCREEN);
        requestWindowFeature(Window.FEATURE_NO_TITLE);
        
        LinearLayout layout = new LinearLayout(appContext);
        layout.setOrientation(LinearLayout.VERTICAL);
        
        FrameLayout.LayoutParams lp = new android.widget.FrameLayout.LayoutParams(0, 0);
        lp.width = Width;
        lp.height = Height-offset*2;
        mGLView.setLayoutParams(lp);
        
        layout.addView(mGLView);
        
        setContentView(layout);
    }
    
    @Override
    protected void onPause() {
        super.onPause();
        mGLView.onPause();
    	WhiteActivity.mediaPlayer.pause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        mGLView.onResume();
        if(nativeMusic() == 1)
        	mediaPlayer.start();        	
    }
    
    private GLSurfaceView mGLView;
    
    private void CopyAssets() { 
        AssetManager assetManager = getAssets(); 
        String[] files = null; 
        try { 
            files = assetManager.list(""); 
        } catch (IOException e) { 
            Log.e("tag", e.getMessage()); 
        } 
        for(int i=0; i<files.length; i++) { 
            InputStream in = null; 
            OutputStream out = null; 
            try { 
              in = assetManager.open(files[i]); 
              out = new FileOutputStream(getApplicationInfo().dataDir + "/" + files[i]); 
              copyFile(in, out); 
              in.close(); 
              in = null; 
              out.flush(); 
              out.close(); 
              out = null; 
            } catch(Exception e) { 
                Log.e("tag", e.getMessage()); 
            }        
        } 
    }
    
    private void copyFile(InputStream in, OutputStream out) throws IOException { 
        byte[] buffer = new byte[1024]; 
        int read; 
        while((read = in.read(buffer)) != -1){ 
          out.write(buffer, 0, read); 
        } 
    } 
    
    static {
        System.loadLibrary("whitenative");
    }
    
    public static native int nativeMusic();
    private static native void nativeLocale(int locale);
}

class DemoGLSurfaceView extends GLSurfaceView {
	public DemoGLSurfaceView(Context context) {
        super(context);
        mRenderer = new DemoRenderer(context);
        setEGLConfigChooser(5,6,5,0,16,8);
        setRenderer(mRenderer);
    }

    public boolean onTouchEvent(final MotionEvent event) {
    	int X = (int)event.getX();
    	int Y = (int)event.getY();
        if (event.getAction() == MotionEvent.ACTION_UP) {
            nativeTouchEnd(X,Y);
            if(WhiteActivity.nativeMusic() == 1)
            {
            	WhiteActivity.mediaPlayer.start();
            }
            else
        	{
            	WhiteActivity.mediaPlayer.pause();
        	}
        }
        if (event.getAction() == MotionEvent.ACTION_DOWN) {
            nativeTouchStart(X,Y);
        }
        if (event.getAction() == MotionEvent.ACTION_MOVE) {
            nativeTouchStart(X,Y);
        }
        return true;
    }

    DemoRenderer mRenderer;
    
    private static native void nativeTouchStart(float X,float Y);
    private static native void nativeTouchEnd(float X,float Y);
}

class DemoRenderer implements GLSurfaceView.Renderer {

	private Context context;
	public DemoRenderer(Context context) {
		this.context = context;
	}
	int tex_num = 48;
	private int[] textures = new int[tex_num];
	public void loadGLTexture(GL10 gl, Context context, int tex_res, int tex_id) {
		//Get the texture from the Android resource directory
		InputStream is = context.getResources().openRawResource(tex_res);
		Bitmap bitmap = null;
		try {
			//BitmapFactory is an Android graphics utility for images
			bitmap = BitmapFactory.decodeStream(is);

		} finally {
			//Always clear and close
			try {
				is.close();
				is = null;
			} catch (IOException e) {
			}
		}
	    
		//Generate one texture pointer...

		//...and bind it to our array
		gl.glBindTexture(GL10.GL_TEXTURE_2D, tex_id);
		
		//Create Nearest Filtered Texture
		gl.glTexParameterf(GL10.GL_TEXTURE_2D, GL10.GL_TEXTURE_MIN_FILTER, GL10.GL_NEAREST);
		gl.glTexParameterf(GL10.GL_TEXTURE_2D, GL10.GL_TEXTURE_MAG_FILTER, GL10.GL_LINEAR);

		//Different possible texture parameters, e.g. GL10.GL_CLAMP_TO_EDGE
		gl.glTexParameterf(GL10.GL_TEXTURE_2D, GL10.GL_TEXTURE_WRAP_S, GL10.GL_REPEAT);
		gl.glTexParameterf(GL10.GL_TEXTURE_2D, GL10.GL_TEXTURE_WRAP_T, GL10.GL_REPEAT);
		
		//Use the Android GLUtils to specify a two-dimensional texture image from our bitmap
		GLUtils.texImage2D(GL10.GL_TEXTURE_2D, 0, bitmap, 0);
		
		//Clean up
		bitmap.recycle();
	}
	
	
	
    public void onSurfaceCreated(GL10 gl, EGLConfig config) {
        gl.glEnable(GL10.GL_BLEND);
        gl.glBlendFunc(GL10.GL_SRC_ALPHA, GL10.GL_ONE_MINUS_SRC_ALPHA);
        
		gl.glGenTextures(tex_num, textures, 0);
    	loadGLTexture(gl, context, R.drawable.table_texture_1, textures[0]);
    	loadGLTexture(gl, context, R.drawable.fire1_01, textures[1]);
    	loadGLTexture(gl, context, R.drawable.fire1_02, textures[2]);
    	loadGLTexture(gl, context, R.drawable.fire1_03, textures[3]);
    	loadGLTexture(gl, context, R.drawable.fire1_04, textures[4]);
    	loadGLTexture(gl, context, R.drawable.fire1_05, textures[5]);
    	loadGLTexture(gl, context, R.drawable.fire1_06, textures[6]);
    	loadGLTexture(gl, context, R.drawable.fire1_07, textures[7]);
    	loadGLTexture(gl, context, R.drawable.fire1_08, textures[8]);
    	loadGLTexture(gl, context, R.drawable.fire1_09, textures[9]);
    	loadGLTexture(gl, context, R.drawable.fire1_10, textures[10]);
    	loadGLTexture(gl, context, R.drawable.fire1_11, textures[11]);
    	loadGLTexture(gl, context, R.drawable.fire1_12, textures[12]);
    	loadGLTexture(gl, context, R.drawable.fire1_13, textures[13]);
    	loadGLTexture(gl, context, R.drawable.fire1_14, textures[14]);
    	loadGLTexture(gl, context, R.drawable.fire1_15, textures[15]);
    	loadGLTexture(gl, context, R.drawable.fire1_16, textures[16]);
    	loadGLTexture(gl, context, R.drawable.fire1_17, textures[17]);
    	loadGLTexture(gl, context, R.drawable.fire1_18, textures[18]);
    	loadGLTexture(gl, context, R.drawable.fire1_19, textures[19]);
    	loadGLTexture(gl, context, R.drawable.fire1_20, textures[20]);
    	loadGLTexture(gl, context, R.drawable.fire1_21, textures[21]);
    	loadGLTexture(gl, context, R.drawable.fire1_22, textures[22]);
    	loadGLTexture(gl, context, R.drawable.fire1_23, textures[23]);
    	loadGLTexture(gl, context, R.drawable.fire1_24, textures[24]);
    	loadGLTexture(gl, context, R.drawable.fire1_25, textures[25]);
    	loadGLTexture(gl, context, R.drawable.cube_texture_1, textures[26]);
    	loadGLTexture(gl, context, R.drawable.cube_texture_lock_1, textures[27]);
    	loadGLTexture(gl, context, R.drawable.button_throw_1, textures[28]);
    	loadGLTexture(gl, context, R.drawable.button_throw_active_1, textures[29]);
    	loadGLTexture(gl, context, R.drawable.button_throw_lock_1, textures[30]);
    	loadGLTexture(gl, context, R.drawable.button_rate_1, textures[31]);
    	loadGLTexture(gl, context, R.drawable.button_rate_active_1, textures[32]);
    	loadGLTexture(gl, context, R.drawable.button_rate_lock_1, textures[33]);
    	loadGLTexture(gl, context, R.drawable.button_exit_1, textures[34]);
    	loadGLTexture(gl, context, R.drawable.button_exit_active_1, textures[35]);
    	loadGLTexture(gl, context, R.drawable.box_texture_1, textures[36]);
    	loadGLTexture(gl, context, R.drawable.frame_texture_1, textures[37]);
    	loadGLTexture(gl, context, R.drawable.wax_texture_1, textures[38]);
    	loadGLTexture(gl, context, R.drawable.coin_texture_1, textures[39]);
    	loadGLTexture(gl, context, R.drawable.final_texture_1, textures[40]);
    	loadGLTexture(gl, context, R.drawable.button_sound_on_1, textures[41]);
    	loadGLTexture(gl, context, R.drawable.button_sound_off_1, textures[42]);
    	loadGLTexture(gl, context, R.drawable.button_music_on_1, textures[43]);
    	loadGLTexture(gl, context, R.drawable.button_music_off_1, textures[44]);
    	loadGLTexture(gl, context, R.drawable.rate, textures[45]);
    	loadGLTexture(gl, context, R.drawable.button_sound_active_1, textures[46]);
    	loadGLTexture(gl, context, R.drawable.button_music_active_1, textures[47]);
    	for(int i = 0; i<=47; i++)
    		putTexId(i,textures[i]);
    	
    	nativeResize(WhiteActivity.Width,WhiteActivity.Height-WhiteActivity.offset*2);
        nativeInit();
        if(WhiteActivity.nativeMusic() == 1)
        {
        	WhiteActivity.mediaPlayer.start();
        }
        else
    	{
        	WhiteActivity.mediaPlayer.pause();
    	}
	}

    public void onSurfaceChanged(GL10 gl, int w, int h) {
        nativeResize(w, h);
    }

    public void onDrawFrame(GL10 gl) {
        nativeRender();
    }
    
    private static native void putTexId(int tex_num, int tex_id);
    private static native void nativeInit();
    private static native void nativeResize(int w, int h);
    private static native void nativeRender();
    private static native void nativeDone();
}
