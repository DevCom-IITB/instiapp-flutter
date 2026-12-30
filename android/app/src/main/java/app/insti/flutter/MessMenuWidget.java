package app.insti.flutter;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.BroadcastReceiver;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Typeface;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.text.SpannableString;
import android.text.Spanned;
import android.text.style.TextAppearanceSpan;
import android.util.Log;
import android.util.TypedValue;
import android.view.ViewGroup;
import android.widget.RemoteViews;

import com.google.gson.Gson;
import com.google.gson.JsonParseException;

import java.time.LocalDate;
import java.time.OffsetTime;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import app.insti.api.RetrofitInterface;
import app.insti.api.ServiceGenerator;
import app.insti.api.model.HostelMessMenu;
import app.insti.api.model.MenuLastUpdated;
import app.insti.api.model.MessMenu;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

/**
 * Implementation of App Widget functionality.
 * Supports meal override via MessMenuWidgetReceiver (one-time, no saving).
 */
public class MessMenuWidget extends AppWidgetProvider {

    private static final String WIDGET_PREFS_NAME = "app.insti.flutter.MessMenuWidget";
    private static final String SELECTED_HOSTEL_PREF_KEY = "selected_hostel";
    private static final String HOSTEL_MENU_PREFIX = "hostel_menu_";
    private static final String LAST_UPDATED_PREFIX = "last_updated_";
    private static final String LAST_UPDATED_API_BASE_URL =
            "http://10.195.160.175:5005/api/";

    // Action sent by the meal buttons via BroadcastReceiver
    public static final String ACTION_MEAL_OVERRIDE = "app.insti.flutter.ACTION_MEAL_OVERRIDE";
    public static final String EXTRA_MEAL_TYPE      = "extra_meal_type";
    public static final String EXTRA_APPWIDGET_ID   = "extra_appwidget_id";

    // Meal type constants (mirrors the logic in displayMessMenu)
    public static final String MEAL_BREAKFAST = "Breakfast";
    public static final String MEAL_LUNCH     = "Lunch";
    public static final String MEAL_SNACKS    = "Snacks";
    public static final String MEAL_DINNER    = "Dinner";
    
    private static final Gson GSON = new Gson();
    // Widget callbacks and Retrofit's Android callbacks run on the main thread.
    private static final Map<Integer, String> pendingMeals = new LinkedHashMap<>();
    private static final List<BroadcastReceiver.PendingResult> pendingBroadcasts = new ArrayList<>();
    private static final Handler mainHandler = new Handler(Looper.getMainLooper());
    private static RetrofitInterface menuApi;
    private static boolean refreshInProgress;
    private static int appMenuVersion;

    // -----------------------------------------------------------------------
    // Core update — called on normal refresh AND after a meal override
    // overrideMeal: if non-null, show this meal instead of the time-based one
    // -----------------------------------------------------------------------
    public static void updateAppWidget(Context context,
                                       AppWidgetManager appWidgetManager,
                                       int appWidgetId,
                                       String overrideMeal) {

        String hostel = loadSelectedHostel(context, appWidgetId);
        HostelMessMenu cachedMenu = readCachedMenu(widgetPrefs(context), hostel);
        if (overrideMeal != null || !pendingMeals.containsKey(appWidgetId)) {
            pendingMeals.put(appWidgetId, overrideMeal);
        }
        renderWidget(context, appWidgetManager, appWidgetId, pendingMeals.get(appWidgetId),
                cachedMenu, hostel, R.string.mess_widget_loading);
        if (overrideMeal != null && cachedMenu != null) {
            // Keep the latest tap only if a background refresh will redraw this widget.
            if (!refreshInProgress) pendingMeals.remove(appWidgetId);
            return;
        }
        if (refreshInProgress) return;
        refreshInProgress = true;
        refreshMenus(context.getApplicationContext(), appWidgetManager);
    }

    static boolean isRefreshing() {
        return refreshInProgress;
    }

    static void holdBroadcast(BroadcastReceiver.PendingResult result) {
        pendingBroadcasts.add(result);
        mainHandler.postDelayed(() -> {
            if (pendingBroadcasts.remove(result)) result.finish();
        }, 8000);
    }

    private static RemoteViews createFrame(Context context, Bundle options) {
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.mess_menu_widget);
        // Clear the click listener when the launcher reuses a previously rendered widget.
        views.setOnClickPendingIntent(R.id.mess_menu_widget, null);
        applyFrameSizing(context, views, options);
        return views;
    }

    private static void refreshMenus(Context context, AppWidgetManager appWidgetManager) {
        final int menuVersionAtStart = appMenuVersion;
        try {
            if (menuApi == null) menuApi = new ServiceGenerator(context).getRetrofitInterface();
            RetrofitInterface retrofit = menuApi;
            retrofit.getInstituteMessMenu().enqueue(new Callback<List<HostelMessMenu>>() {

                @Override
                public void onResponse(Call<List<HostelMessMenu>> call,
                                       Response<List<HostelMessMenu>> response) {
                    if (!response.isSuccessful() || response.body() == null) {
                        Log.e("MessMenuWidget", "Mess menu response unavailable: HTTP " + response.code());
                        finishRefresh(context, appWidgetManager, null);
                        return;
                    }

                    cacheMenus(widgetPrefs(context), response.body(), menuVersionAtStart != appMenuVersion);
                    finishRefresh(context, appWidgetManager, retrofit);
                }

                @Override
                public void onFailure(Call<List<HostelMessMenu>> call, Throwable error) {
                    Log.e("MessMenuWidget", "Mess menu request failed", error);
                    finishRefresh(context, appWidgetManager, null);
                }
            });
        } catch (RuntimeException error) {
            Log.e("MessMenuWidget", "Could not start the mess menu request", error);
            finishRefresh(context, appWidgetManager, null);
        }
    }

    private static void finishRefresh(Context context, AppWidgetManager manager,
                                      RetrofitInterface retrofit) {
        try {
            for (Map.Entry<Integer, String> update : pendingMeals.entrySet()) {
                int widgetId = update.getKey();
                if (manager.getAppWidgetInfo(widgetId) == null) continue;
                String hostel = loadSelectedHostel(context, widgetId);
                HostelMessMenu menu = readCachedMenu(widgetPrefs(context), hostel);
                renderWidget(context, manager, widgetId, update.getValue(), menu, hostel,
                        R.string.mess_widget_unavailable);
                if (retrofit != null) {
                    loadLastUpdated(context, manager, widgetId, hostel, retrofit);
                }
            }
        } finally {
            pendingMeals.clear();
            refreshInProgress = false;
            for (BroadcastReceiver.PendingResult result : pendingBroadcasts) result.finish();
            pendingBroadcasts.clear();
        }
    }

    private static void renderWidget(Context context,
                                     AppWidgetManager appWidgetManager,
                                     int appWidgetId,
                                     String overrideMeal,
                                     HostelMessMenu menu,
                                     String hostel,
                                     int noCacheMessage) {
        RemoteViews views = createFrame(context, appWidgetManager.getAppWidgetOptions(appWidgetId));
        attachMealButtonIntents(context, appWidgetId, views);
        views.setTextViewText(R.id.header_title, formatHostelTitle(hostel));
        views.setTextViewText(R.id.last_updated_text_view, widgetPrefs(context).getString(
                LAST_UPDATED_PREFIX + hostelKey(hostel), "Last updated unavailable"));
        String currentMenu = displayMessMenu(context, views, menu, overrideMeal);
        if (currentMenu == null || currentMenu.trim().isEmpty()) {
            currentMenu = context.getString(menu == null ? noCacheMessage : R.string.mess_widget_no_meal);
        }
        String menuText = currentMenu.replaceAll("[•,\\r\\n]+", " • ")
                .replaceAll("\\s*•\\s*", " • ").trim();

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            RemoteViews row = new RemoteViews(context.getPackageName(), R.layout.meal_list_item);
            row.setTextViewText(R.id.meal_list_item_text, menuText);
            views.setRemoteAdapter(R.id.meal_list_view,
                    new RemoteViews.RemoteCollectionItems.Builder().addItem(0, row).build());
            appWidgetManager.updateAppWidget(appWidgetId, views);
            return;
        }

        SharedPreferences prefs = context.getSharedPreferences(
                MessMenuRemoteViewsFactory.PREFS_NAME, Context.MODE_PRIVATE);
        prefs.edit()
                .putString(
                        MessMenuRemoteViewsFactory.KEY_MENU_PREFIX + appWidgetId,
                        menuText)
                .apply();

        Intent serviceIntent = new Intent(context, MessMenuRemoteViewsService.class);
        serviceIntent.putExtra(MessMenuWidget.EXTRA_APPWIDGET_ID, appWidgetId);
        serviceIntent.setData(Uri.fromParts("instiapp-mess-widget", Integer.toString(appWidgetId), null));
        views.setRemoteAdapter(R.id.meal_list_view, serviceIntent);

        appWidgetManager.updateAppWidget(appWidgetId, views);
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetId, R.id.meal_list_view);
    }

    private static SharedPreferences widgetPrefs(Context context) {
        return context.getSharedPreferences(WIDGET_PREFS_NAME, Context.MODE_PRIVATE);
    }

    private static void applyFrameSizing(Context context, RemoteViews views, Bundle options) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return;

        // Reset the pixel height on views reused from the previous widget version.
        views.setViewLayoutHeight(R.id.widget_content, ViewGroup.LayoutParams.MATCH_PARENT,
                TypedValue.COMPLEX_UNIT_PX);
        int height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT);
        boolean compact = height > 0 && height < 180;
        float density = context.getResources().getDisplayMetrics().density;
        int horizontal = Math.round((compact ? 12 : 16) * density);
        int vertical = Math.round((compact ? 6 : 16) * density);
        views.setViewPadding(R.id.mess_menu_body, horizontal, vertical, horizontal, vertical);
        views.setViewLayoutHeight(R.id.last_updated_text_view, compact ? 30 : 45,
                TypedValue.COMPLEX_UNIT_DIP);
    }

    private static String hostelKey(String hostel) {
        return hostel.trim().replaceFirst("(?i)^H-?", "").toLowerCase(Locale.ROOT);
    }

    private static void cacheMenus(SharedPreferences preferences, List<HostelMessMenu> menus,
                                   boolean fillMissing) {
        SharedPreferences.Editor editor = preferences.edit();
        for (HostelMessMenu menu : menus) {
            if (menu == null || menu.getShortName() == null || menu.getMessMenus() == null) continue;
            String key = hostelKey(menu.getShortName());
            if (key.isEmpty() || (fillMissing && readCachedMenu(preferences, key) != null)) continue;
            editor.putString(HOSTEL_MENU_PREFIX + key, GSON.toJson(menu));
        }
        editor.apply();
    }

    static HostelMessMenu readCachedMenu(SharedPreferences preferences, String hostel) {
        String snapshot = preferences.getString(HOSTEL_MENU_PREFIX + hostelKey(hostel), null);
        if (snapshot == null) return null;
        try {
            HostelMessMenu menu = GSON.fromJson(snapshot, HostelMessMenu.class);
            return menu != null && menu.getMessMenus() != null ? menu : null;
        } catch (JsonParseException error) {
            Log.w("MessMenuWidget", "Could not read the cached mess menu", error);
            return null;
        }
    }

    private static String loadSelectedHostel(Context context, int appWidgetId) {
        String syncedHostel = widgetPrefs(context)
                .getString(SELECTED_HOSTEL_PREF_KEY, null);
        if (syncedHostel != null && !syncedHostel.trim().isEmpty()) {
            return syncedHostel;
        }
        // Keep the hostel of widgets placed before the app started syncing the selection.
        String legacyHostel = widgetPrefs(context).getString("appwidget_" + appWidgetId, "");
        return legacyHostel.trim().isEmpty() ? "1" : legacyHostel;
    }

    static void publishMenus(Context context, String json, boolean fromCache) {
        HostelMessMenu[] menus;
        try {
            menus = GSON.fromJson(json, HostelMessMenu[].class);
        } catch (JsonParseException error) {
            throw new IllegalArgumentException("Invalid menu data", error);
        }
        if (menus == null) throw new IllegalArgumentException("Missing menu data");
        if (!fromCache) appMenuVersion++;
        SharedPreferences preferences = widgetPrefs(context);
        cacheMenus(preferences, Arrays.asList(menus), fromCache);
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        for (int widgetId : manager.getAppWidgetIds(new ComponentName(context, MessMenuWidget.class))) {
            String hostel = loadSelectedHostel(context, widgetId);
            HostelMessMenu menu = readCachedMenu(preferences, hostel);
            if (menu != null) {
                renderWidget(context, manager, widgetId, pendingMeals.get(widgetId), menu,
                        hostel, R.string.mess_widget_unavailable);
            }
        }
    }

    public static void syncSelectedHostel(Context context, String hostel) {
        String selectedHostel = hostel == null ? "" : hostel.trim();
        if (selectedHostel.isEmpty()) {
            throw new IllegalArgumentException("Selected hostel must not be empty");
        }

        widgetPrefs(context)
                .edit()
                .putString(SELECTED_HOSTEL_PREF_KEY, selectedHostel)
                .apply();

        AppWidgetManager appWidgetManager = AppWidgetManager.getInstance(context);
        int[] widgetIds = appWidgetManager.getAppWidgetIds(
                new ComponentName(context, MessMenuWidget.class));
        for (int widgetId : widgetIds) {
            updateAppWidget(context, appWidgetManager, widgetId);
        }
    }

    // Convenience overload used by the original onUpdate path (no override)
    public static void updateAppWidget(Context context,
                                       AppWidgetManager appWidgetManager,
                                       int appWidgetId) {
        updateAppWidget(context, appWidgetManager, appWidgetId, null);
    }

    // -----------------------------------------------------------------------
    // Attach a PendingIntent to each of the four meal buttons.
    // Each intent is a broadcast to MessMenuWidgetReceiver carrying the
    // meal name and widget id — no SharedPreferences involved.
    // -----------------------------------------------------------------------
    private static void attachMealButtonIntents(Context context, int appWidgetId, RemoteViews views) {
        String[] meals    = {MEAL_BREAKFAST, MEAL_LUNCH, MEAL_SNACKS, MEAL_DINNER};
        int[]    buttonIds = {R.id.btn_breakfast, R.id.btn_lunch,
                              R.id.btn_snacks,    R.id.btn_dinner};

        for (int i = 0; i < meals.length; i++) {
            Intent intent = new Intent(context, MessMenuWidgetReceiver.class);
            intent.setAction(ACTION_MEAL_OVERRIDE);
            intent.putExtra(EXTRA_MEAL_TYPE, meals[i]);
            intent.putExtra(EXTRA_APPWIDGET_ID, appWidgetId);
            // Unique request code per meal+widget so PendingIntents are distinct
            int requestCode = appWidgetId * 10 + i;
            PendingIntent pi = PendingIntent.getBroadcast(
                    context, requestCode, intent, PendingIntent.FLAG_IMMUTABLE |
                    PendingIntent.FLAG_UPDATE_CURRENT);
            views.setOnClickPendingIntent(buttonIds[i], pi);
        }
    }

    // -----------------------------------------------------------------------
    // Display helpers
    // -----------------------------------------------------------------------
    private static String displayMessMenu(Context context, RemoteViews views,
                                          HostelMessMenu hostelMessMenu,
                                          String overrideMeal) {
        int hourOfDay = OffsetTime.now().getHour();

        // Determine time-based meal (used when no override is active)
        String timeMeal;
        if (hourOfDay >= 22 || hourOfDay < 10) {
            timeMeal = MEAL_BREAKFAST;
        } else if (hourOfDay < 14) {
            timeMeal = MEAL_LUNCH;
        } else if (hourOfDay < 18) {
            timeMeal = MEAL_SNACKS;
        } else {
            timeMeal = MEAL_DINNER;
        }

        // Resolve which meal to actually display
        String activeMeal = (overrideMeal != null) ? overrideMeal : timeMeal;

        views.setTextViewText(R.id.meal_name_text_view, activeMeal);
        highlightActiveButton(context, views, activeMeal);
        return mealText(hostelMessMenu, activeMeal, hourOfDay);
    }

    static String mealText(HostelMessMenu hostel, String meal, int hourOfDay) {
        if (hostel == null) return "";
        List<MessMenu> days = hostel.getSortedMessMenus();
        int day = MEAL_BREAKFAST.equals(meal) && hourOfDay >= 22 ? 1 : 0;
        if (days.size() <= day) return "";
        MessMenu menu = days.get(day);
        switch (meal) {
            case MEAL_BREAKFAST: return menu.getBreakfast();
            case MEAL_LUNCH: return menu.getLunch();
            case MEAL_SNACKS: return menu.getSnacks();
            default: return menu.getDinner();
        }
    }

    private static void loadLastUpdated(Context context,
                                        AppWidgetManager appWidgetManager,
                                        int appWidgetId,
                                        String hostel,
                                        RetrofitInterface retrofitInterface) {
        if (hostel.trim().isEmpty()) {
            Log.e("MessMenuWidget", "Cannot fetch last-updated date without a hostel");
            return;
        }
        String url = Uri.parse(LAST_UPDATED_API_BASE_URL)
                .buildUpon()
                .appendPath("menu-last-updated")
                .appendPath(formatHostelApiCode(hostel))
                .build()
                .toString();
        retrofitInterface.getMessMenuLastUpdated(url)
                .enqueue(new Callback<MenuLastUpdated>() {
                    @Override
                    public void onResponse(Call<MenuLastUpdated> call,
                                           Response<MenuLastUpdated> response) {
                        if (!response.isSuccessful()) {
                            Log.e("MessMenuWidget", "Last-updated request failed: HTTP "
                                    + response.code());
                            return;
                        }

                        MenuLastUpdated result = response.body();
                        if (result == null || !result.isSuccess()
                                || result.getLastUpdated() == null) {
                            Log.e("MessMenuWidget", "Last-updated response was incomplete");
                            return;
                        }

                        String label = formatLastUpdatedLabel(result.getLastUpdated());
                        if (label == null) {
                            return;
                        }

                        String key = hostelKey(hostel);
                        widgetPrefs(context).edit().putString(LAST_UPDATED_PREFIX + key, label).apply();
                        if (appWidgetManager.getAppWidgetInfo(appWidgetId) == null
                                || !key.equals(hostelKey(loadSelectedHostel(context, appWidgetId)))) {
                            return;
                        }
                        RemoteViews update = new RemoteViews(
                                context.getPackageName(), R.layout.mess_menu_widget);
                        update.setTextViewText(R.id.last_updated_text_view, label);
                        appWidgetManager.partiallyUpdateAppWidget(appWidgetId, update);
                    }

                    @Override
                    public void onFailure(Call<MenuLastUpdated> call, Throwable error) {
                        Log.e("MessMenuWidget", "Last-updated request failed", error);
                    }
                });
    }

    private static String formatLastUpdatedLabel(String timestamp) {
                if (timestamp == null || timestamp.length() < 10) {
                    Log.e("MessMenuWidget", "Invalid last-updated timestamp: " + timestamp);
                    return null;
                }

                try {
                    String date = LocalDate.parse(timestamp.substring(0, 10))
                            .format(DateTimeFormatter.ofPattern("d MMM yyyy", Locale.getDefault()));
                    return "Last updated " + date;
                } catch (DateTimeParseException error) {
                    Log.e("MessMenuWidget", "Could not parse last-updated date: " + timestamp, error);
                    return null;
                }
    }

    private static String formatHostelApiCode(String hostel) {
        String value = hostel.trim();
        if ("tansa".equalsIgnoreCase(value) || "qip".equalsIgnoreCase(value)) {
            return value;
        }
        return "H" + value.replaceFirst("(?i)^H-?", "");
    }

    private static String formatHostelTitle(String hostel) {
        String value = hostel.trim();
        if (value.isEmpty()) {
            return "Mess Menu";
        }
        if ("tansa".equalsIgnoreCase(value) || "qip".equalsIgnoreCase(value)) {
            return value;
        }
        return "H-" + value.replaceFirst("(?i)^H-?", "");
    }

    // Sets the active button to a highlighted background; all others to normal.
    private static void highlightActiveButton(Context context, RemoteViews views, String activeMeal) {
        int[] buttonIds = {R.id.btn_breakfast, R.id.btn_lunch, R.id.btn_snacks, R.id.btn_dinner};
        String[] meals = {MEAL_BREAKFAST, MEAL_LUNCH, MEAL_SNACKS, MEAL_DINNER};
        for (int i = 0; i < buttonIds.length; i++) {
            boolean active = meals[i].equals(activeMeal);
            SpannableString label = new SpannableString(meals[i]);
            if (active) {
                label.setSpan(new TextAppearanceSpan("sans-serif", Typeface.BOLD, -1, null, null),
                        0, label.length(),
                        Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
            }
            views.setTextViewText(buttonIds[i], label);
            views.setInt(buttonIds[i], "setBackgroundResource", active
                    ? R.drawable.meal_button_active_background : R.drawable.meal_button_background);
            views.setTextColor(buttonIds[i], context.getColor(active
                    ? R.color.mess_widget_text_accent : R.color.mess_widget_text_button));
        }
    }

    public static String generateDayString(int day) {
        switch (day) {
            case 1: return "Monday";
            case 2: return "Tuesday";
            case 3: return "Wednesday";
            case 4: return "Thursday";
            case 5: return "Friday";
            case 6: return "Saturday";
            case 7: return "Sunday";
            default: throw new IndexOutOfBoundsException("DayIndexOutOfBounds: " + day);
        }
    }

    @Override
    public void onUpdate(Context context, AppWidgetManager appWidgetManager,
                         int[] appWidgetIds) {
        for (int appWidgetId : appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId);
        }
        if (isRefreshing()) holdBroadcast(goAsync());
    }

    @Override
    public void onDeleted(Context context, int[] appWidgetIds) {
        SharedPreferences.Editor legacyPrefs = widgetPrefs(context).edit();
        SharedPreferences.Editor listPrefs = context.getSharedPreferences(
                MessMenuRemoteViewsFactory.PREFS_NAME, Context.MODE_PRIVATE).edit();
        for (int appWidgetId : appWidgetIds) {
            pendingMeals.remove(appWidgetId);
            legacyPrefs.remove("appwidget_" + appWidgetId);
            listPrefs.remove(MessMenuRemoteViewsFactory.KEY_MENU_PREFIX + appWidgetId);
        }
        legacyPrefs.apply();
        listPrefs.apply();
    }

    @Override
    public void onAppWidgetOptionsChanged(Context context, AppWidgetManager manager,
                                           int appWidgetId, Bundle options) {
        super.onAppWidgetOptionsChanged(context, manager, appWidgetId, options);
        manager.partiallyUpdateAppWidget(appWidgetId, createFrame(context, options));
    }
}
