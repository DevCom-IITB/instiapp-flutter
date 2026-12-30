package app.insti.api;


import java.util.List;

import app.insti.api.model.HostelMessMenu;
import app.insti.api.model.MenuLastUpdated;
import retrofit2.Call;
import retrofit2.http.GET;
import retrofit2.http.Header;
import retrofit2.http.Url;


public interface RetrofitInterface {
    

    @GET("mess")
    Call<List<HostelMessMenu>> getInstituteMessMenu(@Header("Cookie") int sessionID);

    @GET
    Call<MenuLastUpdated> getMessMenuLastUpdated(@Url String url);
}
