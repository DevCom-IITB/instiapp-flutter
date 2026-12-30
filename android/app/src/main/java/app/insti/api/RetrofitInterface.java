package app.insti.api;


import java.util.List;

import app.insti.api.model.HostelMessMenu;
import app.insti.api.model.MenuLastUpdated;
import retrofit2.Call;
import retrofit2.http.GET;
import retrofit2.http.Path;


public interface RetrofitInterface {
    

    @GET("mess")
    Call<List<HostelMessMenu>> getInstituteMessMenu();

    @GET("menu-last-updated/{hostel}")
    Call<MenuLastUpdated> getMessMenuLastUpdated(@Path("hostel") String hostel);
}
