package com.wpo.zaotai;

import android.app.Activity;
import android.content.Intent;
import android.util.Log;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/**
 * 系统分享面板（和 iOS 同名单例 ZtShareNative，方法 share(text)）。
 * 打包时由 tools/android/gradle_setup.sh 放进 Gradle 工程，并在清单里登记。
 */
public class ZtShareNative extends GodotPlugin {
	public ZtShareNative(Godot godot) {
		super(godot);
		Log.i("ZtShareNative", "share plugin loaded");
	}

	@Override
	public String getPluginName() {
		return "ZtShareNative";
	}

	@UsedByGodot
	public void share(final String text) {
		final Activity activity = getActivity();
		if (activity == null) {
			return;
		}
		Log.i("ZtShareNative", "share sheet requested");
		runOnUiThread(() -> {
			Intent send = new Intent(Intent.ACTION_SEND);
			send.setType("text/plain");
			send.putExtra(Intent.EXTRA_TEXT, text);
			activity.startActivity(Intent.createChooser(send, null));
		});
	}
}
