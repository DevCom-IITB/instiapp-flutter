package app.insti.flutter;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.net.Uri;
import android.text.SpannableString;
import android.text.Spanned;
import android.text.style.StyleSpan;
import android.view.View;
import android.widget.RemoteViews;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.time.LocalDate;
import java.time.YearMonth;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import java.util.concurrent.TimeUnit;

public class CalendarWidget extends AppWidgetProvider {
    static final String EXTRA_DATE = "date";
    private static final String SELECT_DATE = "app.insti.flutter.CALENDAR_WIDGET_SELECT_DATE";
    private static final String PREFS = "calendar_widgets";
    private static final String ACCOUNT = "account";
    private static final String DAYS = "days";
    private static final String SYNCED_AT = "synced_at";
    private static final long MAX_AGE_MS = TimeUnit.DAYS.toMillis(1);
    private static final int[] WEEKDAYS = {
            R.id.calendar_weekday_0, R.id.calendar_weekday_1, R.id.calendar_weekday_2,
            R.id.calendar_weekday_3, R.id.calendar_weekday_4, R.id.calendar_weekday_5,
            R.id.calendar_weekday_6
    };
    private static final int[] DATES = {
            R.id.calendar_date_0, R.id.calendar_date_1, R.id.calendar_date_2,
            R.id.calendar_date_3, R.id.calendar_date_4, R.id.calendar_date_5,
            R.id.calendar_date_6
    };
    private static boolean syncing;

    protected boolean showsWeek() {
        return false;
    }

    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        for (int id : ids) render(context, manager, id, showsWeek());
    }

    @Override
    public void onDeleted(Context context, int[] ids) {
        SharedPreferences.Editor editor = prefs(context).edit();
        for (int id : ids) editor.remove(selectionKey(id));
        editor.apply();
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        super.onReceive(context, intent);
        if (!showsWeek() || !SELECT_DATE.equals(intent.getAction())) return;
        int id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID,
                AppWidgetManager.INVALID_APPWIDGET_ID);
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        if (manager.getAppWidgetInfo(id) == null) return;

        LocalDate date = parseDate(intent.getStringExtra(EXTRA_DATE));
        if (isInWeek(date, firstDayOfWeek(LocalDate.now()))) {
            prefs(context).edit().putString(selectionKey(id), date.toString()).apply();
        }
        render(context, manager, id, true);
    }

    static boolean begin(Context context, String account) {
        SharedPreferences preferences = prefs(context);
        if (!account.equals(preferences.getString(ACCOUNT, null))) {
            preferences.edit().clear().putString(ACCOUNT, account).apply();
        }
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        syncing = widgetIds(context, manager, CalendarWidget.class).length > 0
                || widgetIds(context, manager, CalendarWeekWidget.class).length > 0;
        if (syncing) renderAll(context);
        return syncing;
    }

    static void publish(Context context, String account, String days) throws JSONException {
        SharedPreferences preferences = prefs(context);
        if (!account.equals(preferences.getString(ACCOUNT, null))) return;
        new JSONObject(days);
        preferences.edit().putString(DAYS, days)
                .putLong(SYNCED_AT, System.currentTimeMillis()).apply();
    }

    static void finish(Context context, String account) {
        if (!account.equals(prefs(context).getString(ACCOUNT, null))) return;
        if (!syncing) return;
        syncing = false;
        renderAll(context);
    }

    static void clear(Context context) {
        prefs(context).edit().clear().apply();
        syncing = false;
        renderAll(context);
    }

    static JSONArray eventsForDate(Context context, String date) {
        SharedPreferences preferences = prefs(context);
        long age = System.currentTimeMillis() - preferences.getLong(SYNCED_AT, 0);
        if (date == null || age < 0 || age >= MAX_AGE_MS) return null;
        try {
            return new JSONObject(preferences.getString(DAYS, "{}")).optJSONArray(date);
        } catch (JSONException error) {
            return null;
        }
    }

    private static void renderAll(Context context) {
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        for (int id : widgetIds(context, manager, CalendarWidget.class)) {
            render(context, manager, id, false);
        }
        for (int id : widgetIds(context, manager, CalendarWeekWidget.class)) {
            render(context, manager, id, true);
        }
    }

    private static int[] widgetIds(Context context, AppWidgetManager manager,
                                   Class<? extends CalendarWidget> widget) {
        return manager.getAppWidgetIds(new ComponentName(context, widget));
    }

    private static void render(Context context, AppWidgetManager manager, int id, boolean week) {
        LocalDate today = LocalDate.now();
        LocalDate first = firstDayOfWeek(today);
        String selection = week ? prefs(context).getString(selectionKey(id), null) : null;
        LocalDate selected = displayDate(today, selection);

        RemoteViews views = new RemoteViews(context.getPackageName(), week
                ? R.layout.calendar_widget_week : R.layout.calendar_widget_today);
        PendingIntent open = PendingIntent.getActivity(context, 0,
                new Intent(context, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        views.setOnClickPendingIntent(R.id.calendar_status, open);
        JSONArray events = eventsForDate(context, selected.toString());
        int count = events == null ? 0 : events.length();
        if (week) {
            views.setTextViewText(R.id.calendar_month, format(selected, "MMMM yyyy"));
            views.setTextViewText(R.id.calendar_event_count, events == null ? ""
                    : context.getResources().getQuantityString(R.plurals.calendar_widget_events,
                    count, count));
            views.setOnClickPendingIntent(R.id.calendar_month, open);
            bindWeek(context, views, id, first, today, selected);
        } else {
            views.setTextViewText(R.id.calendar_today_date, format(today, "d"));
            views.setTextViewText(R.id.calendar_today_weekday, format(today, "EEE"));
            views.setOnClickPendingIntent(R.id.calendar_today_header, open);
        }

        views.setViewVisibility(R.id.calendar_events, count > 0 ? View.VISIBLE : View.GONE);
        views.setViewVisibility(R.id.calendar_status, count > 0 ? View.GONE : View.VISIBLE);
        int status = R.string.calendar_widget_open;
        if (events != null) {
            status = selected.equals(today) ? R.string.calendar_widget_no_events_today
                    : R.string.calendar_widget_no_events;
        } else if (syncing) {
            status = week ? R.string.calendar_widget_syncing_week : R.string.calendar_widget_syncing;
        }
        views.setTextViewText(R.id.calendar_status, context.getString(status));
        Intent adapter = new Intent(context, CalendarWidgetListService.class)
                .putExtra(EXTRA_DATE, selected.toString())
                .setData(widgetUri("events", id, selected));
        views.setRemoteAdapter(R.id.calendar_events, adapter);
        manager.updateAppWidget(id, views);
        manager.notifyAppWidgetViewDataChanged(id, R.id.calendar_events);
    }

    private static void bindWeek(Context context, RemoteViews views, int id, LocalDate first,
                                 LocalDate today, LocalDate selected) {
        YearMonth displayedMonth = YearMonth.from(selected);
        int blue = context.getColor(R.color.calendar_widget_blue);
        for (int index = 0; index < 7; index++) {
            LocalDate date = first.plusDays(index);
            int dateView = DATES[index];
            boolean active = date.equals(selected);
            boolean isToday = date.equals(today);
            views.setTextViewText(WEEKDAYS[index], format(date, "EEEEE"));
            SpannableString dayLabel = new SpannableString(format(date, "d"));
            if (active || isToday) {
                dayLabel.setSpan(new StyleSpan(Typeface.BOLD), 0, dayLabel.length(),
                        Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
            }
            views.setTextViewText(dateView, dayLabel);
            views.setContentDescription(dateView, format(date, "EEEE, MMMM d")
                    + (isToday ? context.getString(R.string.calendar_widget_today_marker) : "")
                    + (active ? context.getString(R.string.calendar_widget_selected) : ""));
            int background = active ? R.drawable.calendar_widget_selected_date
                    : isToday ? R.drawable.calendar_widget_today_outline : android.R.color.transparent;
            views.setInt(dateView, "setBackgroundResource", background);

            int textColor = active ? Color.WHITE : isToday ? blue : 0xff111111;
            if (!active && !displayedMonth.equals(YearMonth.from(date))) {
                textColor = Color.argb(115, Color.red(textColor), Color.green(textColor),
                        Color.blue(textColor));
            }
            views.setTextColor(dateView, textColor);

            Intent select = new Intent(context, CalendarWeekWidget.class).setAction(SELECT_DATE)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                    .putExtra(EXTRA_DATE, date.toString())
                    .setData(widgetUri("select", id, date));
            PendingIntent tap = PendingIntent.getBroadcast(context, id, select,
                    PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            views.setOnClickPendingIntent(dateView, tap);
            views.setOnClickPendingIntent(WEEKDAYS[index], tap);
        }
    }

    private static LocalDate firstDayOfWeek(LocalDate date) {
        return date.minusDays(date.getDayOfWeek().getValue() % 7);
    }

    static LocalDate displayDate(LocalDate today, String selection) {
        LocalDate date = parseDate(selection);
        return isInWeek(date, firstDayOfWeek(today)) ? date : today;
    }

    private static boolean isInWeek(LocalDate date, LocalDate first) {
        return date != null && !date.isBefore(first) && date.isBefore(first.plusDays(7));
    }

    private static LocalDate parseDate(String date) {
        try {
            return date == null ? null : LocalDate.parse(date);
        } catch (java.time.format.DateTimeParseException error) {
            return null;
        }
    }

    private static String format(LocalDate date, String pattern) {
        return date.format(DateTimeFormatter.ofPattern(pattern, Locale.getDefault()));
    }

    private static Uri widgetUri(String action, int id, LocalDate date) {
        return new Uri.Builder().scheme("instiapp-calendar-widget").authority(action)
                .appendPath(Integer.toString(id)).appendPath(date.toString()).build();
    }

    private static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    private static String selectionKey(int id) {
        return "selected_" + id;
    }
}
