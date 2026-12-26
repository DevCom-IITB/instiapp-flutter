package app.insti.flutter;

import android.content.Intent;
import android.widget.RemoteViews;
import android.widget.RemoteViewsService;

import org.json.JSONArray;
import org.json.JSONObject;

public class CalendarWidgetListService extends RemoteViewsService {
    @Override
    public RemoteViewsFactory onGetViewFactory(Intent intent) {
        final String date = intent.getStringExtra(CalendarWidget.EXTRA_DATE);
        return new RemoteViewsFactory() {
            private JSONArray events;

            @Override public void onCreate() {}

            @Override
            public void onDataSetChanged() {
                events = CalendarWidget.eventsForDate(getApplicationContext(), date);
            }

            @Override public void onDestroy() { events = null; }
            @Override public int getCount() { return events == null ? 0 : events.length(); }
            @Override public RemoteViews getLoadingView() { return null; }
            @Override public int getViewTypeCount() { return 1; }
            @Override public long getItemId(int position) { return position; }
            @Override public boolean hasStableIds() { return false; }

            @Override
            public RemoteViews getViewAt(int position) {
                JSONObject event = events == null ? null : events.optJSONObject(position);
                if (event == null) return null;
                RemoteViews row = new RemoteViews(getPackageName(), R.layout.calendar_widget_event);
                row.setTextViewText(R.id.calendar_event_title, event.optString("title"));
                row.setTextViewText(R.id.calendar_event_time, event.optString("time"));
                return row;
            }
        };
    }
}
