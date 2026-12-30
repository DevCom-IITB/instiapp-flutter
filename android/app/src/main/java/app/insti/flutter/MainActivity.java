package app.insti.flutter;

import android.view.WindowManager;

import org.json.JSONException;

import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
	private static final String CHANNEL_NAME = "instiapp/profile_screen_protection";
	private static final String MESS_MENU_WIDGET_CHANNEL = "instiapp/mess_menu_widget";
	private static final String CALENDAR_WIDGET_CHANNEL = "instiapp/calendar_widget";
	private static final boolean ENABLE_PROFILE_BRIGHTNESS_BOOST = false;
	private Float previousScreenBrightness;

	@Override
	public void configureFlutterEngine(FlutterEngine flutterEngine) {
		super.configureFlutterEngine(flutterEngine);

		new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(), CHANNEL_NAME)
				.setMethodCallHandler((call, result) -> {
					switch (call.method) {
						case "enable":
							if (ENABLE_PROFILE_BRIGHTNESS_BOOST) {
								if (previousScreenBrightness == null) {
									previousScreenBrightness = getWindow().getAttributes().screenBrightness;
								}
								WindowManager.LayoutParams enabledAttributes = getWindow().getAttributes();
								enabledAttributes.screenBrightness = 1.0f;
								getWindow().setAttributes(enabledAttributes);
							}
							getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
							result.success(null);
							break;
						case "disable":
							getWindow().clearFlags(WindowManager.LayoutParams.FLAG_SECURE);
							if (ENABLE_PROFILE_BRIGHTNESS_BOOST && previousScreenBrightness != null) {
								WindowManager.LayoutParams restoredAttributes = getWindow().getAttributes();
								restoredAttributes.screenBrightness = previousScreenBrightness;
								getWindow().setAttributes(restoredAttributes);
								previousScreenBrightness = null;
							}
							result.success(null);
							break;
						default:
							result.notImplemented();
							break;
					}
				});

		new MethodChannel(
				flutterEngine.getDartExecutor().getBinaryMessenger(),
				CALENDAR_WIDGET_CHANNEL)
				.setMethodCallHandler((call, result) -> {
					switch (call.method) {
						case "begin":
							result.success(CalendarWidget.begin(this, (String) call.arguments));
							break;
						case "publish":
							try {
								CalendarWidget.publish(this, call.argument("account"), call.argument("days"));
								result.success(null);
							} catch (JSONException error) {
								result.error("invalid_snapshot", "Could not read calendar days", null);
							}
							break;
						case "finish":
							CalendarWidget.finish(this, (String) call.arguments);
							result.success(null);
							break;
						case "clear":
							CalendarWidget.clear(this);
							result.success(null);
							break;
						default:
							result.notImplemented();
					}
				});

		new MethodChannel(
				flutterEngine.getDartExecutor().getBinaryMessenger(),
				MESS_MENU_WIDGET_CHANNEL)
				.setMethodCallHandler((call, result) -> {
					if ("publishMenus".equals(call.method)) {
						try {
							MessMenuWidget.publishMenus(
									this, call.argument("menus"), Boolean.TRUE.equals(call.argument("fromCache")));
							result.success(null);
						} catch (IllegalArgumentException error) {
							result.error("invalid_menus", "Could not read mess menus", null);
						}
						return;
					}
					if (!"syncHostel".equals(call.method)) {
						result.notImplemented();
						return;
					}

					String hostel = call.argument("hostel");
					if (hostel == null || hostel.trim().isEmpty()) {
						result.error("invalid_hostel", "Hostel must not be empty", null);
						return;
					}

					try {
						MessMenuWidget.syncSelectedHostel(this, hostel);
						result.success(null);
					} catch (IllegalArgumentException error) {
						result.error("invalid_hostel", error.getMessage(), null);
					}
				});
	}
}
