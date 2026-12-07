import 'dart:async';

// import 'package:InstiApp/src/blocs/ia_bloc.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:InstiApp/src/blocs/ia_bloc.dart';
import 'package:InstiApp/src/routes/communitypostpage.dart';
import 'package:InstiApp/src/blocs/community_post_bloc.dart';
import 'package:InstiApp/src/api/model/communityPost.dart';
import 'package:InstiApp/src/routes/createpost_form.dart';
import 'package:InstiApp/src/routes/userpage.dart';
import 'package:InstiApp/src/utils/share_url_maker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:fwfh_selectable_text/fwfh_selectable_text.dart';
import 'package:intl/intl.dart';
import 'package:photo_view/photo_view.dart';
// import 'package:share/share.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:InstiApp/src/routes/communitydetails.dart';

// ignore: unnecessary_import

import '../bloc_provider.dart';


String fixImageUrl(String? url) {
  if (url == null || url.isEmpty) return "";
  
  // Replace localhost with your ngrok URL
  if (url.startsWith("http://localhost:8000")) {
    return url.replaceFirst(
      "http://localhost:8000", 
      "https://af698a114ff6.ngrok-free.app"  // Your actual server URL
    );
  }
  
  return url;
}

String defUrl = "https://devcom-iitb.org/images/logos/DC_footer.png";

String thumbnailUrl(String url, {int dim = 100}) {
  return url;
  // TODO: Fix this
  // .replaceFirst(
  //     "api.insti.app/static/", "img.insti.app/static/$dim/");
}

class NullableCircleAvatar extends StatelessWidget {
  final String url;
  final IconData fallbackIcon;
  final double radius;
  final String? heroTag;
  final bool photoViewable;
  final Color? backgroundColor;
  NullableCircleAvatar(this.url, this.fallbackIcon,
      {this.radius = 24,
      this.heroTag,
      this.photoViewable = false,
      this.backgroundColor});

  @override
  Widget build(BuildContext context) {
    return url != ""
        ? (photoViewable
            ? InkWell(
                onTap: () {
                  Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => HeroPhotoViewWrapper(
                          imageProvider: CachedNetworkImageProvider(url),
                          heroTag: heroTag!,
                          minScale: PhotoViewComputedScale.contained * 0.9,
                          maxScale: PhotoViewComputedScale.contained * 2.0,
                        ),
                      ));
                },
                child: heroTag != null
                    ? Hero(
                        tag: heroTag!,
                        child: CircleAvatar(
                          radius: radius,
                          backgroundImage: CachedNetworkImageProvider(
                            thumbnailUrl(url),
                            // url,
                          ),
                          backgroundColor: backgroundColor,
                        ),
                      )
                    : CircleAvatar(
                        radius: radius,
                        backgroundImage: CachedNetworkImageProvider(
                          thumbnailUrl(url),
                          // url,
                        ),
                        backgroundColor: backgroundColor,
                      ),
              )
            : heroTag != null
                ? Hero(
                    tag: heroTag!,
                    child: CircleAvatar(
                      radius: radius,
                      backgroundImage: CachedNetworkImageProvider(
                        thumbnailUrl(url),
                        // url,
                      ),
                      backgroundColor: backgroundColor,
                    ),
                  )
                : CircleAvatar(
                    radius: radius,
                    backgroundImage: CachedNetworkImageProvider(
                      thumbnailUrl(url),
                      // url,
                    ),
                    backgroundColor: backgroundColor,
                  ))
        : heroTag != null
            ? Hero(
                tag: heroTag!,
                child: CircleAvatar(
                  radius: radius,
                  child: Icon(fallbackIcon, size: radius),
                  backgroundColor: backgroundColor,
                ))
            : CircleAvatar(
                radius: radius,
                child: Icon(fallbackIcon, size: radius),
                backgroundColor: backgroundColor,
              );
  }
}

class HeroPhotoViewWrapper extends StatefulWidget {
  const HeroPhotoViewWrapper(
      {required this.imageProvider,
      this.loadingChild,
      this.backgroundDecoration,
      this.minScale,
      this.maxScale,
      required this.heroTag,
      this.theme});

  final ImageProvider imageProvider;
  final Widget? loadingChild;
  final BoxDecoration? backgroundDecoration;
  final dynamic minScale;
  final dynamic maxScale;
  final String heroTag;
  final ThemeData? theme;

  @override
  HeroPhotoViewWrapperState createState() {
    return new HeroPhotoViewWrapperState();
  }
}

class HeroPhotoViewWrapperState extends State<HeroPhotoViewWrapper> {
  // late SystemUiOverlayStyle saveStyle;

  @override
  void initState() {
    super.initState();
    // saveStyle = SystemChrome.latestStyle!;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  }

  @override
  void dispose() {
    super.dispose();
    // SystemChrome.setSystemUIOverlayStyle(saveStyle);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        automaticallyImplyLeading: true,
      ),
      body: Container(
          constraints: BoxConstraints.expand(
            height: MediaQuery.of(context).size.height,
          ),
          child: PhotoView(
            imageProvider: widget.imageProvider,
            loadingBuilder: (_, __) => widget.loadingChild ?? Container(),
            backgroundDecoration: widget.backgroundDecoration,
            minScale: widget.minScale,
            maxScale: widget.maxScale,
            heroAttributes: PhotoViewHeroAttributes(tag: widget.heroTag),
          )),
    );
  }
}

class SelectableWidgetFactory extends WidgetFactory with SelectableTextFactory {
  @override
  SelectionChangedCallback? get selectableTextOnChanged => (selection, cause) {
        // do something when the selection changes
      };
}

class CommonHtml extends StatelessWidget {
  final String? data;
  final TextStyle defaultTextStyle;

  CommonHtml({this.data, required this.defaultTextStyle});

  @override
  Widget build(BuildContext context) {
    return data != null
        ? HtmlWidget(
            data ?? "",
            textStyle: defaultTextStyle,
            factoryBuilder: () => SelectableWidgetFactory(),
            onTapUrl: (link) async {
              if (await canLaunchUrl(Uri.parse(link))) {
                await launchUrl(
                  Uri.parse(link),
                  mode: LaunchMode.externalApplication,
                );
                return true;
              } else {
                throw "Couldn't launch $link";
              }
            },
          )
        : CircularProgressIndicatorExtended(
            label: Text("Loading content"),
          );
  }
}

// class CommonHtmlBlog extends StatelessWidget {
//   final String? data;
//   final String? query;
//   final TextStyle defaultTextStyle;

//   CommonHtmlBlog({this.data, required this.defaultTextStyle, this.query});

//   @override
//   Widget build(BuildContext context1) {
//     // var theme = Theme.of(context1);
//     // var bloc = BlocProvider.of(context1)!.bloc;
//     // print(data);
//     return data != null
//         ? Html(
//             shrinkWrap: true,
//             data: data,
//             onLinkTap: (link, _, __, ____) async {
//               //print(link);
//               if (await canLaunchUrl(Uri.parse(link!))) {
//                 await launchUrl(
//                   Uri.parse(link),
//                   mode: LaunchMode.externalApplication,
//                 );
//               } else {
//                 throw "Couldn't launch $link";
//               }
//             },
//             customRender: {
//               "img": (context, child) {
//                 var attributes = context.tree.element!.attributes;
//                 return Text(attributes['src'] ?? attributes['href'] ?? "<img>");
//               },
//               "a": (context, child) {
//                 var attributes = context.tree.element!.attributes;
//                 var innerHtml = context.tree.element?.innerHtml;
//                 return InkWell(
//                   onTap: () async {
//                     if (await canLaunchUrl(Uri.parse(attributes['href']!))) {
//                       await launchUrl(
//                         Uri.parse(attributes['href']!),
//                         mode: LaunchMode.externalApplication,
//                       );
//                     }
//                   },
//                   child: Text(
//                     innerHtml ?? "",
//                     style: TextStyle(
//                         color: Colors.lightBlue,
//                         decoration: TextDecoration.underline),
//                   ),
//                   // child: RichText(
//                   //   textScaleFactor:2,
//                   //   text: highlight(node.innerHtml,"electro"),
//                   // )
//                 );
//               },
//               "p": (context, child) {
//                 // String text =context.tree.element?.innerHtml??"";
//                 var nodes = context.tree.element?.children;
//                 var nodes1 = context.tree.element?.nodes;
//                 // print(nodes1);
//                 // print(nodes);
//                 List<Widget> w = [];
//                 int j = 0;

//                 // for(int i=0;i<(nodes1?.length??0);i++ ){
//                 //
//                 // }

//                 for (int i = 0; i < (nodes1?.length ?? 0); i++) {
//                   if (j >= (nodes?.length ?? 0)) j = (nodes?.length ?? 0) - 1;
//                   // nodes?.length==0?print(""):print(nodes![j].localName);
//                   // print(nodes1![i].runtimeType);
//                   String type = nodes1![i].runtimeType.toString();
//                   if (type == "Text") {
//                     w.add(SelectableText.rich(
//                       highlight(
//                           refineText(nodes1[i].text!), query ?? '', context1),
//                       //strutStyle: StrutStyle.fromTextStyle(theme.textTheme.subtitle1!.copyWith(color: Colors.lightBlue)),
//                     ));
//                   } else if (type == "Element") {
//                     if (nodes![j].localName == "a") {
//                       var attributes = nodes[j].attributes;
//                       var innerHtml = nodes[j].innerHtml;
//                       w.add(InkWell(
//                         onTap: () async {
//                           if (await canLaunchUrl(
//                               Uri.parse(attributes['href']!))) {
//                             await launchUrl(
//                               Uri.parse(attributes['href']!),
//                               mode: LaunchMode.externalApplication,
//                             );
//                           }
//                         },
//                         child: Text(
//                           innerHtml,
//                           style: TextStyle(
//                               color: Colors.lightBlue,
//                               decoration: TextDecoration.underline),
//                         ),
//                         // child: RichText(
//                         //   textScaleFactor:2,
//                         //   text: highlight(node.innerHtml,"electro"),
//                         // )
//                       ));
//                     } else if (nodes[j].localName == "strong") {
//                       w.add(SelectableText.rich(
//                         highlight(
//                             refineText(nodes[j].text), query ?? '', context1,
//                             isStrong: true),
//                         // strutStyle: StrutStyle.fromTextStyle(theme.textTheme.headline5!
//                         //     .copyWith(fontWeight: FontWeight.w900),height: 0.7, fontWeight: FontWeight.w900 )
//                       ));
//                     } else if (nodes[j].localName == "br") {
//                       w.add(SelectableText.rich(
//                         highlight(" \n", query ?? '', context1),
//                         // strutStyle: StrutStyle.fromTextStyle(theme.textTheme.headline5!
//                         //     .copyWith(fontWeight: FontWeight.w900),height: 0.7, fontWeight: FontWeight.w900 )
//                       ));
//                     }
//                     j++;
//                   }
//                 }
//                 return Container(
//                   padding: const EdgeInsets.fromLTRB(0, 2, 6, 2),
//                   alignment: Alignment.centerLeft,
//                   child: Wrap(
//                     children: w,
//                   ),
//                 );
//                 // return RichText(
//                 //       textScaleFactor:1,
//                 //       text: highlight(refineText(text),query?? ''),
//                 //     );
//               },
//               "td": (context, child) {
//                 String text = context.tree.element?.innerHtml ?? "";
//                 // text="    "+text+"   ";
//                 return Padding(
//                   padding: const EdgeInsets.fromLTRB(0, 2, 6, 2),
//                   child: SelectableText.rich(
//                     highlight(refineText(text), query ?? '', context1),
//                   ),
//                 );
//               },
//               "th": (context, child) {
//                 String text = context.tree.element?.innerHtml ?? "";
//                 // text="    "+text+"   ";
//                 return Padding(
//                   padding: const EdgeInsets.fromLTRB(0, 2, 6, 2),
//                   child: SelectableText.rich(
//                     highlight(refineText(text), query ?? '', context1),
//                   ),
//                 );
//               },
//               "table": (context, child) {},
//               "thread": (context, child) {}
//               // "td":(context,child){
//               //   context.tree.style.padding=const EdgeInsets.only(
//               //     left: 12.0,
//               //     top: 12.0,
//               //     right: 12.0,
//               //   );
//               //   context.tree.style.width=500;
//               //   print(context.tree.style.width);
//               // }
//             },
//           )
//         : CircularProgressIndicatorExtended(
//             label: Text("Loading content"),
//           );
//   }

//   TextSpan highlight(String result, String query, BuildContext context,
//       {bool isStrong = false}) {
//     var bloc = BlocProvider.of(context)!.bloc;
//     var theme = Theme.of(context);
//     // print(result);
//     TextStyle posRes =
//         TextStyle(color: Colors.white, backgroundColor: bloc.accentColor);
//     TextStyle? negRes = isStrong
//         ? theme.textTheme.subtitle2
//             ?.copyWith(fontWeight: FontWeight.w700, fontSize: 13)
//         : theme.textTheme.subtitle2?.copyWith(
//             fontSize:
//                 13); // TextStyle(backgroundColor: bloc.bloc.brightness.toColor().withOpacity(1.0),);
//     if (result == "" || query == "")
//       return TextSpan(text: result, style: negRes);
//     result.replaceAll('\n', " ").replaceAll(" ", "");

//     var refinedMatch = result.toLowerCase();
//     var refinedsearch = query.toLowerCase();

//     if (refinedMatch.contains(refinedsearch)) {
//       if (refinedMatch.substring(0, refinedsearch.length) == refinedsearch) {
//         return TextSpan(
//             style: posRes,
//             text: result.substring(0, refinedsearch.length),
//             children: [
//               highlight(result.substring(refinedsearch.length), query, context),
//             ]);
//       } else if (refinedsearch.length == refinedMatch.length) {
//         return TextSpan(text: result, style: posRes);
//       } else {
//         return TextSpan(
//             style: negRes,
//             text: result.substring(0, refinedMatch.indexOf(refinedsearch)),
//             children: [
//               highlight(result.substring(refinedMatch.indexOf(refinedsearch)),
//                   query, context)
//             ]);
//       }
//     } else if (!refinedMatch.contains(refinedsearch)) {
//       return TextSpan(text: result, style: negRes);
//     }

//     return TextSpan(
//       text: result.substring(0, refinedMatch.indexOf(refinedsearch)),
//       style: negRes,
//       children: [
//         highlight(result.substring(refinedMatch.indexOf(refinedsearch)), query,
//             context)
//       ],
//     );
//   }
// }

/// A container that is typically used with [Scaffold.bottomNavigationBar], and
/// can have a notch along the top that makes room for an overlapping
/// [FloatingActionButton].
///
/// Typically used with a [Scaffold] and a [FloatingActionButton].
///
/// {@tool sample}
/// ```dart
/// Scaffold(
///   bottomNavigationBar: BottomAppBar(
///     color: Colors.white,
///     child: bottomAppBarContents,
///   ),
///   floatingActionButton: FloatingActionButton(onPressed: null),
/// )
/// ```
/// {@end-tool}
///
/// See also:
///
///  * [ComputeNotch] a function used for creating a notch in a shape.
///  * [ScaffoldGeometry.floatingActionBarComputeNotch] the [ComputeNotch] used to
///    make a notch for the [FloatingActionButton]
///  * [FloatingActionButton] which the [BottomAppBar] makes a notch for.
///  * [AppBar] for a toolbar that is shown at the top of the screen.
class MyBottomAppBar extends StatelessWidget {
  /// Creates a bottom application bar.
  ///
  /// The [color], [elevation], and [clipBehavior] arguments must not be null.
  const MyBottomAppBar({
    Key? key,
    this.color,
    this.elevation = 8.0,
    this.shape,
    this.clipBehavior = Clip.none,
    this.notchMargin = 4.0,
    this.child,
    this.iconSize,
  })  : assert(elevation >= 0.0),
        super(key: key);

  /// The widget below this widget in the tree.
  ///
  /// {@macro flutter.widgets.child}
  ///
  /// Typically this the child will be a [Row], with the first child
  /// being an [IconButton] with the [Icons.menu] icon.
  final Widget? child;

  /// The bottom app bar's background color.
  ///
  /// When null defaults to [ThemeData.bottomAppBarColor].
  final Color? color;

  /// The z-coordinate at which to place this bottom app bar. This controls the
  /// size of the shadow below the bottom app bar.
  ///
  /// Defaults to 8, the appropriate elevation for bottom app bars.
  final double elevation;

  /// The notch that is made for the floating action button.
  ///
  /// If null the bottom app bar will be rectangular with no notch.
  final NotchedShape? shape;

  /// {@macro flutter.widgets.Clip}
  final Clip clipBehavior;

  /// The margin between the [FloatingActionButton] and the [BottomAppBar]'s
  /// notch.
  ///
  /// Not used if [shape] is null.
  final double notchMargin;

  /// The default icon size of all [Icon]'s and [IconButton]'s in [child]
  ///
  /// Default value is 24.0
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);

    return BottomAppBar(
      clipBehavior: clipBehavior,
      color: color,
      elevation: elevation,
      notchMargin: notchMargin,
      shape: shape,
      child: IconTheme.merge(
        data: IconThemeData(
          color: theme.primaryIconTheme.color,
          size: iconSize ?? 30.0,
        ),
        child: child!,
      ),
    );
  }
}

class CircularProgressIndicatorExtended extends StatelessWidget {
  CircularProgressIndicatorExtended({
    Key? key,
    this.label,
    this.size = 18,
  }) : super(key: key);

  final Widget? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        SizedBox(
          height: size,
          width: size,
          child: CircularProgressIndicator(
            valueColor:
                new AlwaysStoppedAnimation<Color>(theme.colorScheme.secondary),
            strokeWidth: 2,
          ),
        ),
      ]..addAll(label != null
          ? [
              SizedBox(
                width: 12.0,
              ),
              label!
            ]
          : []),
    );
  }
}

// class MapEntry {
//   int key;
//   String val;

//   MapEntry(this.key, this.val);
// }

// class CommunityPostWidget extends StatefulWidget {
//   // const CommunityPostWidget({Key? key}) : super(key: key);
//   final CommunityPost communityPost;
//   final void Function()? onPressedComment;
//   final bool shouldTap;
//   final CPType postType;

//   CommunityPostWidget({
//     required this.communityPost,
//     this.onPressedComment,
//     this.shouldTap = true,
//     this.postType = CPType.All,
//   });
//   @override
//   State<CommunityPostWidget> createState() =>
//       _CommunityPostWidgetState(communityPost: communityPost);
// }

// class _CommunityPostWidgetState extends State<CommunityPostWidget> {
//   CommunityPost communityPost;
//   bool contentExpanded = false;
//   bool isAnon = false;
//   _CommunityPostWidgetState({required this.communityPost});

//   bool showSelf() {
//     if (widget.postType == CPType.YourPosts) return true;
//     return !(communityPost.deleted == true);
//   }

//   @override
//   Widget build(BuildContext context) {
//     if (!showSelf()) {
//       return Container();
//     }

//     ThemeData theme = Theme.of(context);
//     InstiAppBloc bloc = BlocProvider.of(context)!.bloc;
//     CommunityPostBloc communityPostBloc = bloc.communityPostBloc;
//     String content = communityPost.content ?? "";
//     int contentChars = widget.postType == CPType.Featured
//         ? communityPost.imageUrl == null || communityPost.imageUrl!.length == 0
//             ? 310
//             : 30
//         : 310;
//     if (widget.postType == CPType.All) {
//       if (communityPost.anonymous == true) {
//         isAnon = true;
//       } else {
//         isAnon = false;
//       }
//     } else {
//       isAnon = false;
//     }

//     void Function()? postOnTap = contentExpanded ||
//             content.length <= contentChars ||
//             widget.postType == CPType.Featured
//         ? widget.shouldTap && (communityPost.status == 1)
//             ? () => CommunityPostPage.navigateWith(
//                 context, bloc.communityPostBloc, communityPost)
//             : null
//         : () => setState(() {
//               contentExpanded = true;
//             });

//     return Container(
//       width: CPType.Featured == widget.postType ? 300 : null,
//       margin: widget.shouldTap
//           ? EdgeInsets.all(10)
//           : EdgeInsets.symmetric(horizontal: 10),
//       decoration: BoxDecoration(
//         borderRadius: BorderRadius.circular(10),
//         color: theme.colorScheme.surface,
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Container(
//             decoration: BoxDecoration(
//                 border: Border(
//                     bottom: BorderSide(
//                         width: 1,
//                         color: theme.colorScheme.surfaceContainerHighest))),
//             child: ListTile(
//               leading: NullableCircleAvatar(
//                 isAnon
//                     ? "https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcSM9q9XJKxlskry5gXTz1OXUyem5Ap59lcEGg&usqp=CAU"
//                     : communityPost.postedBy?.userProfilePictureUrl ?? "",
//                 Icons.person,
//                 radius: 18,
//               ),
//               title: Text(
//                 isAnon
//                     ? "Anonymous User"
//                     : (communityPost.postedBy?.userName ?? "Anonymous user") +
//                         ((communityPost.anonymous ?? false) ? " (Anon)" : ""),
//                 style: theme.textTheme.bodyMedium,
//               ),
//               subtitle: Text(
//                 DateFormat("dd MMM, yyyy")
//                     .format(DateTime.parse(communityPost.timeOfCreation!)),
//                 style: theme.textTheme.bodySmall,
//               ),
//               trailing: Container(
//                 width: widget.postType == CPType.Featured
//                     ? 100
//                     : MediaQuery.of(context).size.width / 3,
//                 child: Row(
//                   mainAxisAlignment: MainAxisAlignment.end,
//                   children: [
//                     communityPost.status != 1 || communityPost.deleted == true
//                         ? Container(
//                             decoration: BoxDecoration(
//                               border: Border.all(
//                                 width: 1,
//                                 color: communityPost.deleted == true
//                                     ? Color(0xFFF24822)
//                                     : communityPost.status == 0
//                                         ? Color(0xFFFFCD29)
//                                         : Color(0xFFF24822),
//                               ),
//                               borderRadius: BorderRadius.circular(100),
//                             ),
//                             padding: EdgeInsets.symmetric(
//                                 horizontal: 10, vertical: 5),
//                             child: Text(
//                               communityPost.deleted == true
//                                   ? "Deleted"
//                                   : communityPost.status == 0
//                                       ? "Pending"
//                                       : communityPost.status == 2
//                                           ? "Rejected"
//                                           : "Reported",
//                               style: theme.textTheme.bodySmall?.copyWith(
//                                 color: communityPost.deleted == true
//                                     ? Color(0xFFF24822)
//                                     : communityPost.status == 0
//                                         ? Color(0xFFFFCD29)
//                                         : Color(0xFFF24822),
//                               ),
//                             ),
//                           )
//                         : Container(),
//                     PopupMenuButton<int>(
//                       itemBuilder: (context) {
//                         List<PopupMenuItem<int>> items = [];

//                         bool isAuthor = communityPost.postedBy?.userID ==
//                             bloc.currSession!.profile!.userID;

//                         bool isAdmin = bloc.hasPermission(
//                             communityPost.community?.body ?? "", "AppP");

//                         if (isAuthor) {
//                           items.add(
//                             PopupMenuItem(
//                               value: 1,
//                               // row has two child icon and text.
//                               child: Row(
//                                 children: [
//                                   Icon(Icons.edit),
//                                   SizedBox(
//                                     // sized box with width 10
//                                     width: 10,
//                                   ),
//                                   Text("Edit")
//                                 ],
//                               ),
//                               onTap: () => Future(() async {
//                                 CommunityPost? post =
//                                     (await Navigator.of(context).pushNamed(
//                                   "/posts/add",
//                                   arguments:
//                                       NavigateArguments(post: communityPost),
//                                 )) as CommunityPost?;
//                                 if (post != null) {
//                                   setState(() {
//                                     communityPost = post;
//                                   });
//                                 }
//                               }),
//                             ),
//                           );
//                         }

//                         if ((isAuthor || isAdmin) &&
//                             !(communityPost.deleted == true)) {
//                           items.add(
//                             PopupMenuItem(
//                               value: 2,
//                               // row has two child icon and text
//                               child: Row(
//                                 children: [
//                                   Icon(Icons.delete),
//                                   SizedBox(
//                                     // sized box with width 10
//                                     width: 10,
//                                   ),
//                                   Text("Delete")
//                                 ],
//                               ),
//                               onTap: () async {
//                                 await communityPostBloc.deleteCommunityPost(
//                                     communityPost.id ?? "");
//                                 setState(() {
//                                   communityPost.deleted = true;
//                                 });
//                               },
//                             ),
//                           );
//                         }
//                         if (isAdmin) {
//                           items.add(
//                             PopupMenuItem(
//                               value: 3,
//                               // row has two child icon and text
//                               child: Row(
//                                 children: [
//                                   Icon((communityPost.featured ?? false)
//                                       ? Icons.published_with_changes_sharp
//                                       : Icons.push_pin_outlined),
//                                   SizedBox(
//                                     // sized box with width 10
//                                     width: 10,
//                                   ),
//                                   Text((communityPost.featured ?? false)
//                                       ? "Unpin from featured"
//                                       : "Pin to featured")
//                                 ],
//                               ),
//                               onTap: () async {
//                                 bool isFeatured =
//                                     !(communityPost.featured ?? false);

//                                 await bloc.communityPostBloc
//                                     .featureCommunityPost(
//                                         communityPost.id!, isFeatured);

//                                 setState(() {
//                                   communityPost.featured = isFeatured;
//                                 });
//                               },
//                             ),
//                           );
//                         }

//                         items.add(
//                           PopupMenuItem(
//                             value: 4,
//                             // row has two child icon and text
//                             child: Row(
//                               children: [
//                                 Icon(Icons.share),
//                                 SizedBox(
//                                   // sized box with width 10
//                                   width: 10,
//                                 ),
//                                 Text("Share")
//                               ],
//                             ),
//                             onTap: () async {
//                               await Share.share(
//                                   "Check this post: ${ShareURLMaker.getCommunityPostURL(communityPost)}");
//                             },
//                           ),
//                         );
//                         return items;
//                       },
//                       // offset: Offset(0, 100),
//                       elevation: 2,
//                       tooltip: "More",
//                       icon: Icon(
//                         Icons.more_vert,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//               contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 0),
//               minVerticalPadding: 0,
//               dense: true,
//               horizontalTitleGap: 4,
//               onTap: communityPost.postedBy != null &&
//                       !(communityPost.anonymous ?? false)
//                   ? () => UserPage.navigateWith(
//                       context, bloc, communityPost.postedBy)
//                   : null,
//             ),
//           ),
//           GestureDetector(
//             onTap: contentExpanded ||
//                     content.length <= contentChars ||
//                     widget.postType == CPType.Featured
//                 ? widget.shouldTap && (communityPost.status == 1)
//                     ? () => CommunityPostPage.navigateWith(
//                         context, bloc.communityPostBloc, communityPost)
//                     : null
//                 : () => setState(() {
//                       contentExpanded = true;
//                     }),
//             child: Container(
//                 padding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     SelectableLinkify(
//                       text: content.length > contentChars && !contentExpanded
//                           ? content.substring(0, contentChars - 10) +
//                               (contentExpanded ? "" : "...")
//                           : content,
//                       onOpen: (link) async {
//                         if (await canLaunchUrl(Uri.parse(link.url))) {
//                           await launchUrl(
//                             Uri.parse(link.url),
//                             mode: LaunchMode.externalApplication,
//                           );
//                         }
//                       },
//                       onTap: postOnTap,
//                     ),
//                     Text.rich(
//                       new TextSpan(
//                         children: !contentExpanded &&
//                                 content.length > contentChars
//                             ? [
//                                 new TextSpan(
//                                   text: 'Read More.',
//                                   style: theme.textTheme.titleSmall?.copyWith(
//                                       color: theme.colorScheme.primary),
//                                   // recognizer: new TapGestureRecognizer()
//                                   //   ..onTap = () => setState(() {
//                                   //         contentExpanded = true;
//                                   //       }),
//                                 )
//                               ]
//                             : [],
//                       ),
//                     ),
//                   ],
//                 )
//                 // child: Text(
//                 //   communityPost.content ?? '''post''',
//                 // ),
//                 ),
//           ),
//           communityPost.imageUrl != null
//               ? GestureDetector(
//                   onTap: widget.postType == CPType.Featured
//                       ? () => CommunityPostPage.navigateWith(
//                           context, bloc.communityPostBloc, communityPost)
//                       : null,
//                   child: Container(
//                     padding: EdgeInsets.symmetric(horizontal: 10),
//                     child: ImageGallery(
//                       images: (widget.postType == CPType.Featured
//                           ? [communityPost.imageUrl![0]]
//                           : communityPost.imageUrl)!,
//                     ),
//                   ),
//                 )
//               : Container(),
//           _buildFooter(theme, bloc, communityPost),
//         ],
//       ),
//     );
//   }

//   Widget _buildFooter(
//       ThemeData theme, InstiAppBloc bloc, CommunityPost communityPost) {
//     switch (widget.postType) {
//       case CPType.All:
//       case CPType.YourPosts:
//         int numReactions = communityPost.reactionCount?.values
//                 .reduce((sum, element) => sum + element) ??
//             0;
//         return Container(
//           decoration: BoxDecoration(
//             borderRadius: BorderRadius.circular(10),
//             color: theme.colorScheme.surface,
//           ),
//           child: Container(
//             padding: EdgeInsets.symmetric(horizontal: 15, vertical: 5),
//             decoration: BoxDecoration(
//               // border:
//               //     Border(top: BorderSide(color: theme.colorScheme.surfaceVariant)),
//               color: theme.colorScheme.surface,
//               boxShadow: [
//                 BoxShadow(
//                   offset: Offset(0, 3),
//                   blurRadius: 30,
//                   spreadRadius: -18,
//                   color: theme.colorScheme.onSurface,
//                 ),
//               ],
//               borderRadius: BorderRadius.circular(10),
//             ),
//             child: Row(
//               mainAxisAlignment: MainAxisAlignment.spaceBetween,
//               children: [
//                 Row(
//                   children: [
//                     PopupMenuButton<int>(
//                       onSelected: (val) async {
//                         await bloc.communityPostBloc
//                             .updateUserCommunityPostReaction(
//                                 communityPost, val);

//                         setState(() {
//                           if ((communityPost.userReaction ?? -1) != -1) {
//                             communityPost.reactionCount![
//                                     communityPost.userReaction!.toString()] =
//                                 (communityPost.reactionCount![communityPost
//                                             .userReaction!
//                                             .toString()] ??
//                                         1) -
//                                     1;
//                           }
//                           communityPost.reactionCount![val.toString()] =
//                               (communityPost.reactionCount![val.toString()] ??
//                                               0) +
//                                           (communityPost.userReaction ?? -1) ==
//                                       val
//                                   ? 0
//                                   : 1;
//                           communityPost.userReaction =
//                               communityPost.userReaction == val ? -1 : val;
//                         });
//                       },
//                       itemBuilder: (BuildContext context) {
//                         return [
//                           new PopupMenuWidget(
//                             height: 20,
//                             child: Container(
//                               padding: EdgeInsets.symmetric(horizontal: 5),
//                               child: new Row(
//                                 mainAxisAlignment:
//                                     MainAxisAlignment.spaceBetween,
//                                 children: emojis
//                                     .asMap()
//                                     .entries
//                                     .map(
//                                       (e) => Container(
//                                         color:
//                                             e.key == communityPost.userReaction
//                                                 ? Colors.blue
//                                                 : Colors.transparent,
//                                         child: InkWell(
//                                           onTap: () =>
//                                               Navigator.of(context).pop(e.key),
//                                           child:
//                                               Image.asset(e.value, width: 30),
//                                         ),
//                                       ),
//                                     )
//                                     .toList(),
//                               ),
//                             ),
//                           ),
//                         ];
//                       },
//                       child: Row(children: [
//                         communityPost.userReaction == -1
//                             ? Icon(
//                                 Icons.add_reaction_outlined,
//                                 size: 20,
//                               )
//                             : Image.asset(emojis[communityPost.userReaction!],
//                                 width: 20),
//                         numReactions > 0
//                             ? Container(
//                                 margin: EdgeInsets.symmetric(horizontal: 5),
//                                 padding: EdgeInsets.all(5),
//                                 decoration: BoxDecoration(
//                                   borderRadius: BorderRadius.circular(100),
//                                   color:
//                                       theme.colorScheme.surfaceContainerHighest,
//                                 ),
//                                 child: Row(
//                                   children: emojis
//                                       .asMap()
//                                       .entries
//                                       .map(
//                                         (e) => (communityPost.reactionCount?[
//                                                         e.key.toString()] ??
//                                                     0) >
//                                                 0
//                                             ? Image.asset(e.value, width: 20)
//                                             : Container(),
//                                       )
//                                       .toList(),
//                                 ),
//                               )
//                             : Container(),
//                         numReactions > 0
//                             ? Text(
//                                 numReactions.toString(),
//                                 style: theme.textTheme.bodySmall,
//                               )
//                             : Container(),
//                       ]),
//                     ),
//                     Container(
//                       margin: EdgeInsets.only(left: 15),
//                       child: Row(
//                         children: [
//                           IconButton(
//                             padding: EdgeInsets.zero,
//                             constraints: BoxConstraints(),
//                             icon: Icon(
//                               Icons.mode_comment_outlined,
//                               color: theme.colorScheme.onSurfaceVariant,
//                               size: 20,
//                             ),
//                             onPressed: widget.onPressedComment ??
//                                 (widget.shouldTap && (communityPost.status == 1)
//                                     ? () => CommunityPostPage.navigateWith(
//                                         context,
//                                         bloc.communityPostBloc,
//                                         communityPost)
//                                     : null),
//                           ),
//                           SizedBox(width: 3),
//                           Text((communityPost.commentsCount ?? 0).toString(),
//                               style: theme.textTheme.bodySmall),
//                         ],
//                       ),
//                     )
//                   ],
//                 ),
//                 IconButton(
//                     onPressed: () async {
//                       await Share.share(
//                           "Check this post: ${ShareURLMaker.getCommunityPostURL(communityPost)}");
//                     },
//                     padding: EdgeInsets.zero,
//                     constraints: BoxConstraints(),
//                     icon: Icon(
//                       Icons.share_outlined,
//                       color: theme.colorScheme.onSurfaceVariant,
//                       size: 20,
//                     ))
//               ],
//             ),
//           ),
//         );
//       case CPType.PendingPosts:
//         return Padding(
//           padding: const EdgeInsets.symmetric(horizontal: 8),
//           child: Row(
//             mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//             children: [
//               Expanded(
//                 flex: 1,
//                 child: TextButton(
//                   style: TextButton.styleFrom(
//                     foregroundColor: theme.colorScheme.onSurfaceVariant,
//                     backgroundColor: theme.colorScheme.surfaceContainerHighest,
//                   ),
//                   child: Text("Disapprove"),
//                   onPressed: () {
//                     bloc.communityPostBloc
//                         .updateCommunityPostStatus(communityPost.id!, 2);
//                   },
//                 ),
//               ),
//               SizedBox(width: 5),
//               Expanded(
//                 flex: 1,
//                 child: TextButton(
//                   style: TextButton.styleFrom(
//                     foregroundColor: theme.colorScheme.primary,
//                     backgroundColor: theme.colorScheme.primaryContainer,
//                   ),
//                   child: Text("Approve"),
//                   onPressed: () {
//                     bloc.communityPostBloc
//                         .updateCommunityPostStatus(communityPost.id!, 1);
//                   },
//                 ),
//               ),
//             ],
//           ),
//         );
//       case CPType.ReportedContent:
//         return Padding(
//           padding: const EdgeInsets.symmetric(horizontal: 8),
//           child: Row(
//             mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//             children: [
//               Expanded(
//                 flex: 1,
//                 child: TextButton(
//                   style: TextButton.styleFrom(
//                     foregroundColor: theme.colorScheme.onSurfaceVariant,
//                     backgroundColor: theme.colorScheme.surfaceContainerHighest,
//                   ),
//                   child: Text("Ignore"),
//                   onPressed: () {
//                     bloc.communityPostBloc
//                         .updateCommunityPostStatus(communityPost.id!, 1);
//                   },
//                 ),
//               ),
//               SizedBox(width: 5),
//               Expanded(
//                 flex: 1,
//                 child: TextButton(
//                   style: TextButton.styleFrom(
//                     foregroundColor: theme.colorScheme.primary,
//                     backgroundColor: theme.colorScheme.primaryContainer,
//                   ),
//                   child: Text("Delete"),
//                   onPressed: () {
//                     bloc.communityPostBloc
//                         .updateCommunityPostStatus(communityPost.id!, 2);
//                   },
//                 ),
//               ),
//             ],
//           ),
//         );

//       default:
//         return Container();
//     }
//   }
// }

class CommunityPostWidget extends StatefulWidget {
  final CommunityPost communityPost;
  final void Function()? onPressedComment;
  final bool shouldTap;
  final CPType postType;

  CommunityPostWidget({
    required this.communityPost,
    this.onPressedComment,
    this.shouldTap = true,
    this.postType = CPType.All,
  });

  @override
  State<CommunityPostWidget> createState() => _CommunityPostWidgetState();
}

class _CommunityPostWidgetState extends State<CommunityPostWidget> {
  bool contentExpanded = false;
  bool isAnon = false;
  late CommunityPost communityPost;

  @override
  void initState() {
    super.initState();
    communityPost = widget.communityPost;
    isAnon = widget.postType == CPType.All
        ? (communityPost.anonymous == true)
        : false;
  }

  bool showSelf() {
    if (widget.postType == CPType.YourPosts) return true;
    return !(communityPost.deleted == true);
  }

  int _calculateContentChars() {
    return widget.postType == CPType.Featured
        ? communityPost.imageUrl == null || communityPost.imageUrl!.isEmpty
            ? 300
            : 50
        : 300;
  }

  int _calculateTotalReactions() {
    if (communityPost.reactionCount == null) return 0;

    int total = 0;
    communityPost.reactionCount!.forEach((key, value) {
      total += value;
    });
    return total;
  }

  void Function()? _getContentTapHandler() {
    final contentChars = _calculateContentChars();
    final content = communityPost.content ?? "";

    if (contentExpanded ||
        content.length <= contentChars ||
        widget.postType == CPType.Featured) {
      return widget.shouldTap && (communityPost.status == 1)
          ? () => CommunityPostPage.navigateWith(context,
              BlocProvider.of(context)!.bloc.communityPostBloc, communityPost)
          : null;
    } else {
      return () => setState(() {
            contentExpanded = true;
          });
    }
  }

  void Function()? _getCommentHandler() {
    return widget.shouldTap && (communityPost.status == 1)
        ? () => CommunityPostPage.navigateWith(context,
            BlocProvider.of(context)!.bloc.communityPostBloc, communityPost)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    if (!showSelf()) return Container();

    final content = communityPost.content ?? "";
    final contentChars = _calculateContentChars();
    final numReactions = _calculateTotalReactions();

    // For non-featured posts, use full width with new layout
    if (widget.postType != CPType.Featured) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: Colors.white),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Main content row - avatar and content
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar container (60px wide with 6px padding on each side)
                Container(
                  width: 60,
                  padding: EdgeInsets.only(right: 12),
                  child: GestureDetector(
                    onTap: communityPost.postedBy != null &&
                            !(communityPost.anonymous ?? false)
                        ? () => UserPage.navigateWith(
                            context,
                            BlocProvider.of(context)!.bloc,
                            communityPost.postedBy)
                        : null,
                    child: NullableCircleAvatar(
                      isAnon
                          ? "https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcSM9q9XJKxlskry5gXTz1OXUyem5Ap59lcEGg&usqp=CAU"
                          : communityPost.postedBy?.userProfilePictureUrl ?? "",
                      Icons.person,
                      radius: 24, // 48px diameter
                    ),
                  ),
                ),

                // Content area (takes remaining space)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      _buildHeader(),

                      SizedBox(
                        height: 6,
                      ),

                      // Main content
                      _buildContent(content, contentChars),

                      // Images
                      if (communityPost.imageUrl != null &&
                          communityPost.imageUrl!.isNotEmpty)
                        _buildFiles(),
                    ],
                  ),
                ),
              ],
            ),

            SizedBox(
              height: 12,
            ),
            // In your post display widget...
            if (communityPost.isPoll == true && communityPost.poll != null)
              PollViewer(
                poll: communityPost.poll!,
                onVoted: (List<String> selectedOptionIds) {
                  // Call your BLoC or client here to send the votes to the backend.
                  // e.g., bloc.communityPostBloc.voteOnPoll(post.id, selectedOptionIds);
                  print("User voted for options: $selectedOptionIds");
                  BlocProvider.of(context)!
                      .bloc
                      .communityPostBloc
                      .voteOnPoll(communityPost.id!, selectedOptionIds);
                },
              ),
            

            // Footer with actions - outside the row, full width
            _buildFooter(numReactions),
          ],
        ),
      );
    }

    // For featured posts, keep the original card-style layout
    return Container(
      width: 300,
      margin: EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Color(0xFFF8F9FA),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFeaturedHeader(),
          _buildContent(content, contentChars),
          if (communityPost.imageUrl != null &&
              communityPost.imageUrl!.isNotEmpty)
            _buildFeaturedImages(),
          _buildFeaturedFooter(numReactions),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 24,
      width: double.infinity,
      child: Row(
        children: [
          // User name with overflow handling
          GestureDetector(
            onTap: communityPost.postedBy != null &&
                    !(communityPost.anonymous ?? false)
                ? () => UserPage.navigateWith(context,
                    BlocProvider.of(context)!.bloc, communityPost.postedBy)
                : null,
            child: Text(
              isAnon
                  ? "Anonymous User"
                  : communityPost.postedBy?.userName ?? "Anonymous user",
              style: TextStyle(
                fontFamily: 'DM Sans',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.black,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),

          SizedBox(width: 12),

          // Date
          Text(
            DateFormat("dd MMM, yyyy")
                .format(DateTime.parse(communityPost.timeOfCreation!)),
            style: TextStyle(
              fontFamily: 'DM Sans',
              fontSize: 13,
              color: Color.fromRGBO(68, 68, 68, 1),
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),

          Spacer(),

          // Three-dot menu
          _buildMenuButton(),
        ],
      ),
    );
  }

  Widget _buildFeaturedHeader() {

    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE5E5E5), width: 1)),
      ),
      child: Row(
        children: [
          NullableCircleAvatar(
            isAnon
                ? "https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcSM9q9XJKxlskry5gXTz1OXUyem5Ap59lcEGg&usqp=CAU"
                : communityPost.postedBy?.userProfilePictureUrl ?? "",
            Icons.person,
            radius: 16,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAnon
                      ? "Anonymous User"
                      : communityPost.postedBy?.userName ?? "Anonymous user",
                  style: TextStyle(
                    fontFamily: 'DM Sans',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1D1D1D),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  DateFormat("MMM dd, yyyy")
                      .format(DateTime.parse(communityPost.timeOfCreation!)),
                  style: TextStyle(
                    fontFamily: 'DM Sans',
                    fontSize: 12,
                    color: Color.fromRGBO(68, 68, 68, 1),
                  ),
                ),
              ],
            ),
          ),
          _buildMenuButton(),
        ],
      ),
    );
  }

  Widget _buildContent(String content, int contentChars) {
    return InkWell(
      onTap: _getContentTapHandler(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 50),
          SelectableLinkify(
            text: content.length > contentChars && !contentExpanded
                ? content.substring(0, contentChars) +
                    (contentExpanded ? "" : "...")
                : content,
            onOpen: (link) async {
              if (await canLaunchUrl(Uri.parse(link.url))) {
                await launchUrl(Uri.parse(link.url),
                    mode: LaunchMode.externalApplication);
              }
            },
            style: TextStyle(
              fontFamily: 'DM Sans',
              fontSize: 16,
              color: Colors.black,
              height: 1.25,
            ),
          ),
          if (!contentExpanded && content.length > contentChars)
            GestureDetector(
              onTap: () => setState(() {
                contentExpanded = true;
              }),
              child: Text(
                'Read More',
                style: TextStyle(
                  fontFamily: 'DM Sans',
                  fontSize: 16,
                  color: Color.fromRGBO(48, 111, 220, 1),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFeaturedImages() {
    final images = communityPost.imageUrl!;
    if (images.isEmpty) return Container();

    // For featured posts, show only first image
    return Container(
      width: double.infinity,
      height: 180,
      margin: EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          images[0],
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              color: Color(0xFFF0F0F0),
              child: Icon(Icons.error_outline, color: Color(0xFF666666)),
            );
          },
        ),
      ),
    );
  }

  // Widget _buildImagePlaceholder() {
  //   return Container(
  //     color: Color(0xFFF0F0F0),
  //     child: Icon(Icons.error_outline, color: Color(0xFF666666)),
  //   );
  // }

  Widget _buildFooter(int numReactions) {
    final commentsCount = communityPost.commentsCount ?? 0;

    switch (widget.postType) {
      case CPType.All:
      case CPType.YourPosts:
        return Container(
          width: double.infinity,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Reactions
              _buildReactionButton(numReactions),
              Container(
                height: 24,
                width: 1,
                color: Color.fromRGBO(217, 217, 217, 1),
              ),
              // Comments
              _buildCommentButton(commentsCount),
              Container(
                height: 24,
                width: 1,
                color: Color.fromRGBO(217, 217, 217, 1),
              ),
              // Share
              _buildShareButton(),
            ],
          ),
        );

      case CPType.PendingPosts:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Color(0xFFF0F0F0),
                ),
                child: Text(
                  "Disapprove",
                  style: TextStyle(
                    fontFamily: 'DM Sans',
                    color: Color(0xFF666666),
                  ),
                ),
                onPressed: () {
                  BlocProvider.of(context)!
                      .bloc
                      .communityPostBloc
                      .updateCommunityPostStatus(communityPost.id!, 2);
                },
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Color(0xFF1DA1F2),
                ),
                child: Text(
                  "Approve",
                  style: TextStyle(
                    fontFamily: 'DM Sans',
                    color: Colors.white,
                  ),
                ),
                onPressed: () {
                  BlocProvider.of(context)!
                      .bloc
                      .communityPostBloc
                      .updateCommunityPostStatus(communityPost.id!, 1);
                },
              ),
            ),
          ],
        );

      case CPType.ReportedContent:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Color(0xFFF0F0F0),
                ),
                child: Text(
                  "Ignore",
                  style: TextStyle(
                    fontFamily: 'DM Sans',
                    color: Color(0xFF666666),
                  ),
                ),
                onPressed: () {
                  BlocProvider.of(context)!
                      .bloc
                      .communityPostBloc
                      .updateCommunityPostStatus(communityPost.id!, 1);
                },
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Color(0xFFF24822),
                ),
                child: Text(
                  "Delete",
                  style: TextStyle(
                    fontFamily: 'DM Sans',
                    color: Colors.white,
                  ),
                ),
                onPressed: () {
                  BlocProvider.of(context)!
                      .bloc
                      .communityPostBloc
                      .updateCommunityPostStatus(communityPost.id!, 2);
                },
              ),
            ),
          ],
        );

      default:
        return Container();
    }
  }

  Widget _buildFeaturedFooter(int numReactions) {
    final commentsCount = communityPost.commentsCount ?? 0;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildReactionButton(numReactions),
          _buildCommentButton(commentsCount),
          _buildShareButton(),
        ],
      ),
    );
  }

  Widget _buildReactionButton(int numReactions) {
    final bloc = BlocProvider.of(context)!.bloc;

    return PopupMenuButton<int>(
      onSelected: (val) => _handleReactionSelection(val, bloc),
      itemBuilder: (BuildContext context) {
        return <PopupMenuEntry<int>>[
          _buildReactionMenu(),
        ];
      },
      child: Row(
        children: [
          communityPost.userReaction == -1
              ? Icon(Icons.emoji_emotions_outlined,
                  size: 20, color: Color.fromRGBO(68, 68, 68, 1))
              : Image.asset(_getEmojiPath(communityPost.userReaction!),
                  width: 20),
          SizedBox(width: 6),
          Text(
            '$numReactions reactions',
            style: TextStyle(
              fontFamily: 'DM Sans',
              fontSize: 12,
              color: Color.fromRGBO(68, 68, 68, 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentButton(int commentsCount) {
    return GestureDetector(
      onTap: widget.onPressedComment ?? _getCommentHandler(),
      child: Row(
        children: [
          Icon(Icons.chat_bubble_outline,
              size: 20, color: Color.fromRGBO(68, 68, 68, 1)),
          SizedBox(width: 6),
          Text(
            '$commentsCount comments',
            style: TextStyle(
              fontFamily: 'DM Sans',
              fontSize: 12,
              color: Color.fromRGBO(68, 68, 68, 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShareButton() {
    return GestureDetector(
      onTap: () => Share.share(
          "Check this post: ${ShareURLMaker.getCommunityPostURL(communityPost)}"),
      child: Row(
        children: [
          Icon(Icons.share_outlined, size: 20, color: Color(0xFF666666)),
          SizedBox(
            width: 6,
          ),
          Text(
            'Share',
            style: TextStyle(
              fontFamily: 'DM Sans',
              fontSize: 12,
              color: Color.fromRGBO(68, 68, 68, 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuButton() {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: Color.fromRGBO(242, 242, 242, 1), // light gray background
        shape: BoxShape.circle,
      ),
      child: Center(
        child: PopupMenuButton<int>(
          padding: EdgeInsets.zero, // removes default icon padding
          constraints: BoxConstraints(), // removes default min constraints
          icon: Icon(Icons.more_vert, size: 18, color: Colors.black),
          itemBuilder: (context) => _buildMenuItems(
              BlocProvider.of(context)!.bloc), // your menu items
        ),
      ),
    );
  }

  List<PopupMenuItem<int>> _buildMenuItems(InstiAppBloc bloc) {
    final communityPostBloc = bloc.communityPostBloc;
    List<PopupMenuItem<int>> items = [];

    bool isAuthor =
        communityPost.postedBy?.userID == bloc.currSession!.profile!.userID;
    bool isAdmin =
        bloc.hasPermission(communityPost.community?.body ?? "", "AppP");

    if (isAuthor) {
      items.add(
        PopupMenuItem(
          value: 1,
          child: Row(
            children: [
              Icon(Icons.edit, size: 20, color: Color(0xFF666666)),
              SizedBox(width: 8),
              Text(
                "Edit",
                style: TextStyle(fontFamily: 'DM Sans'),
              )
            ],
          ),
          onTap: () => Future(() async {
            CommunityPost? post = (await Navigator.of(context).pushNamed(
              "/posts/add",
              arguments: NavigateArguments(post: communityPost),
            )) as CommunityPost?;
            if (post != null) {
              setState(() {
                communityPost = post;
              });
            }
          }),
        ),
      );
    }

    if ((isAuthor || isAdmin) && !(communityPost.deleted == true)) {
      items.add(
        PopupMenuItem(
          value: 2,
          child: Row(
            children: [
              Icon(Icons.delete, size: 20, color: Color(0xFF666666)),
              SizedBox(width: 8),
              Text(
                "Delete",
                style: TextStyle(fontFamily: 'DM Sans'),
              )
            ],
          ),
          onTap: () async {
            await communityPostBloc.deleteCommunityPost(communityPost.id ?? "");
            setState(() {
              communityPost.deleted = true;
            });
          },
        ),
      );
    }

    if (isAdmin) {
      items.add(
        PopupMenuItem(
          value: 3,
          child: Row(
            children: [
              Icon(
                  (communityPost.featured ?? false)
                      ? Icons.published_with_changes_sharp
                      : Icons.push_pin_outlined,
                  size: 20,
                  color: Color(0xFF666666)),
              SizedBox(width: 8),
              Text(
                (communityPost.featured ?? false)
                    ? "Unpin from featured"
                    : "Pin to featured",
                style: TextStyle(fontFamily: 'DM Sans'),
              )
            ],
          ),
          onTap: () async {
            bool isFeatured = !(communityPost.featured ?? false);
            await bloc.communityPostBloc
                .featureCommunityPost(communityPost.id!, isFeatured);
            setState(() {
              communityPost.featured = isFeatured;
            });
          },
        ),
      );
    }

    items.add(
      PopupMenuItem(
        value: 4,
        child: Row(
          children: [
            Icon(Icons.share, size: 20, color: Color(0xFF666666)),
            SizedBox(width: 8),
            Text(
              "Share",
              style: TextStyle(fontFamily: 'DM Sans'),
            )
          ],
        ),
        onTap: () async {
          await Share.share(
              "Check this post: ${ShareURLMaker.getCommunityPostURL(communityPost)}");
        },
      ),
    );

    return items;
  }

  PopupMenuWidget<int> _buildReactionMenu() {
    return PopupMenuWidget<int>(
      height: 20,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: _getEmojis()
              .asMap()
              .entries
              .map(
                (e) => Container(
                  color: e.key == communityPost.userReaction
                      ? Color(0xFF1DA1F2).withOpacity(0.2)
                      : Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(e.key),
                    child: Image.asset(e.value, width: 30),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  void _handleReactionSelection(int val, InstiAppBloc bloc) async {
    await bloc.communityPostBloc
        .updateUserCommunityPostReaction(communityPost, val);

    setState(() {
      if ((communityPost.userReaction ?? -1) != -1) {
        communityPost.reactionCount![communityPost.userReaction!.toString()] =
            (communityPost.reactionCount![
                        communityPost.userReaction!.toString()] ??
                    1) -
                1;
      }
      communityPost.reactionCount![val.toString()] =
          (communityPost.reactionCount![val.toString()] ?? 0) +
              ((communityPost.userReaction ?? -1) == val ? 0 : 1);
      communityPost.userReaction = communityPost.userReaction == val ? -1 : val;
    });
  }

  List<String> _getEmojis() {
    return [
      "assets/communities/emojis/like.png",
      "assets/communities/emojis/love.png",
      "assets/communities/emojis/laugh.png",
      "assets/communities/emojis/surprise.png",
      "assets/communities/emojis/cry.png",
      "assets/communities/emojis/angry.png",
    ];
  }

  String _getEmojiPath(int index) {
    final emojis = _getEmojis();
    return index >= 0 && index < emojis.length ? emojis[index] : emojis[0];
  }

  // Helper widget to decide what to display based on the file URL
Widget _buildFileItem(String fileUrl) {
  final uri = Uri.parse(fixImageUrl(fileUrl));
  final fileExtension = uri.path.split('.').last.toLowerCase();

  // List of common image extensions
  const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'];

  if (imageExtensions.contains(fileExtension)) {
    return Image.network(
      fixImageUrl(fileUrl),
      fit: BoxFit.cover,
      // Ensure the full container is covered
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) {
        return _buildImagePlaceholder();
      },
    );
  } else {
    // Return an icon based on the file type
    IconData iconData;
    switch (fileExtension) {
      case 'pdf':
        iconData = Icons.picture_as_pdf;
        break;
      case 'mp3':
      case 'wav':
      case 'aac':
        iconData = Icons.audiotrack;
        break;
      case 'doc':
      case 'docx':
        iconData = Icons.article;
        break;
      default:
        iconData = Icons.insert_drive_file;
    }
    return InkWell(
      onTap: () async {
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        else {
          // Optional: Show a snackbar or message if the URL can't be launched
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Could not open file")),
          );
        }
      },
      child: Container(
        color: Color(0xFFF0F0F0),
        child: Center(
          child: Icon(iconData, color: Color(0xFF666666), size: 40),
        ),
      ),
    );
  }
}


// Renamed from _buildImages to _buildFiles
Widget _buildFiles() {
  final files = communityPost.imageUrl!; // This variable now holds URLs for any file
  final fileCount = files.length;

  if (fileCount == 0) return Container();

  return Container(
    width: double.infinity,
    margin: EdgeInsets.only(top: 12, bottom: 8),
    child: _buildFileGrid(files, fileCount), // Renamed function call
  );
}

// Renamed from _buildFeaturedImages to _buildFeaturedContent

// Renamed from _buildImageGrid to _buildFileGrid
Widget _buildFileGrid(List<String> files, int fileCount) {
  switch (fileCount) {
    case 1:
      // Simplified case 1: Removed FutureBuilder and dynamic aspect ratio
      return AspectRatio(
        aspectRatio: 16 / 9, // Using a standard aspect ratio
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _buildFileItem(files[0]),
        ),
      );

    case 2:
      // Simplified case 2: Removed FutureBuilder and complex calculations
      return Container(
        height: 200, // Fixed height for consistency
        child: Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _buildFileItem(files[0]),
              ),
            ),
            SizedBox(width: 4),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _buildFileItem(files[1]),
              ),
            ),
          ],
        ),
      );

    case 3:
      return Container(
        height: 200,
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: ClipRRect(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                ),
                child: _buildFileItem(files[0]),
              ),
            ),
            SizedBox(width: 4),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.only(
                        topRight: Radius.circular(8),
                      ),
                      child: _buildFileItem(files[1]),
                    ),
                  ),
                  SizedBox(height: 4),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.only(
                        bottomRight: Radius.circular(8),
                      ),
                      child: _buildFileItem(files[2]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

    case 4:
      return LayoutBuilder(
        builder: (context, constraints) {
          final totalWidth = constraints.maxWidth;
          final spacing = 4.0;
          final itemSize = (totalWidth - spacing) / 2;

          return Column(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: itemSize,
                    height: itemSize,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _buildFileItem(files[0]),
                    ),
                  ),
                  SizedBox(width: spacing),
                  SizedBox(
                    width: itemSize,
                    height: itemSize,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _buildFileItem(files[1]),
                    ),
                  ),
                ],
              ),
              SizedBox(height: spacing),
              Row(
                children: [
                  SizedBox(
                    width: itemSize,
                    height: itemSize,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _buildFileItem(files[2]),
                    ),
                  ),
                  SizedBox(width: spacing),
                  SizedBox(
                    width: itemSize,
                    height: itemSize,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _buildFileItem(files[3]),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );

    default: // 5 or more
      return LayoutBuilder(
        builder: (context, constraints) {
          final totalWidth = constraints.maxWidth;
          final spacing = 4.0;
          final leftWidth = (totalWidth - spacing) / 2;
          final gridItemSize = (leftWidth - spacing) / 2;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: leftWidth,
                height: leftWidth,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _buildFileItem(files[0]),
                ),
              ),
              SizedBox(width: spacing),
              Column(
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: gridItemSize,
                        height: gridItemSize,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _buildFileItem(files[1]),
                        ),
                      ),
                      SizedBox(width: spacing),
                      SizedBox(
                        width: gridItemSize,
                        height: gridItemSize,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _buildFileItem(files[2]),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: spacing),
                  Row(
                    children: [
                      SizedBox(
                        width: gridItemSize,
                        height: gridItemSize,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _buildFileItem(files[3]),
                        ),
                      ),
                      SizedBox(width: spacing),
                      SizedBox(
                        width: gridItemSize,
                        height: gridItemSize,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _buildFileItem(files[4]),
                              if (files.length > 5)
                                Positioned.fill(
                                  child: Container(
                                    color: Color(0xB3000000),
                                    child: Center(
                                      child: Text(
                                        "+${files.length - 5}",
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              )
            ],
          );
        },
      );
  }
}

// This placeholder is now used by _buildFileItem for image errors
Widget _buildImagePlaceholder() {
  return Container(
    color: Color(0xFFF0F0F0),
    child: Icon(Icons.error_outline, color: Color(0xFF666666)),
  );
}


// REMOVED: The following methods are no longer needed as we removed the
// dynamic aspect ratio logic which only worked for images.
//
// Future<ImageInfo> _getImageInfo(String imageUrl) { ... }
// BorderRadius _getGridImageBorderRadius(int index, int total) { ... }
  
}

/// An arbitrary widget that lives in a popup menu
class PopupMenuWidget<T> extends PopupMenuEntry<T> {
  const PopupMenuWidget({
    Key? key,
    required this.height,
    required this.child,
  }) : super(key: key);
  final Widget child;

  @override
  final double height;

  @override
  _PopupMenuWidgetState createState() => _PopupMenuWidgetState();

  @override
  bool represents(T? value) => false;
}

class _PopupMenuWidgetState extends State<PopupMenuWidget> {
  @override
  Widget build(BuildContext context) => widget.child;
}


