package app.insti.api.model;

import com.google.gson.annotations.SerializedName;

public class MenuLastUpdated {
    @SerializedName("hostel")
    private String hostel;

    @SerializedName("last_updated")
    private String lastUpdated;

    @SerializedName("success")
    private boolean success;

    public String getHostel() {
        return hostel;
    }

    public String getLastUpdated() {
        return lastUpdated;
    }

    public boolean isSuccess() {
        return success;
    }
}
