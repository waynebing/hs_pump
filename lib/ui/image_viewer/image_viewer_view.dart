import 'package:cached_network_image/cached_network_image.dart';
import 'package:ecare_health_flutter/entity/image_list_entity.dart';
import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

class ImageViewerPage extends StatefulWidget {
  final String? imageUrl;

  const ImageViewerPage({super.key, required this.imageUrl});

  @override
  ImageViewerState createState() {
    return ImageViewerState();
  }
}

class ImageViewerState extends State<ImageViewerPage> {
  late PageController controller;
  List<ImageEntity> imageList = [];
  int currentIndex = 0;

  @override
  void initState() {
    imageList.clear();
    ImageEntity entity = ImageEntity();
    entity.imageUrl = widget.imageUrl;
    entity.index = 0;
    imageList.add(entity);
    controller = PageController(initialPage: currentIndex);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () {
        Navigator.pop(context);
      },
      child: Stack(
        children: [
          Positioned(
              child: PhotoViewGallery.builder(
            scrollPhysics: const BouncingScrollPhysics(),
            builder: (BuildContext context, int index) {
              return PhotoViewGalleryPageOptions(
                imageProvider: _getImageProvider(index),
                minScale: PhotoViewComputedScale.contained,
              );
            },
            itemCount: imageList.length,
            loadingBuilder: (
              BuildContext context,
              ImageChunkEvent? event,
            ) {
              return Container();
            },
            pageController: controller,
            enableRotation: false,
            onPageChanged: (index) {
              currentIndex = index;
              setState(() {});
            },
          )),
          // Positioned(
          //   //图片index显示
          //   top: MediaQuery.of(context).padding.top + 15.w,
          //   width: MediaQuery.of(context).size.width,
          //   child: Center(
          //     child: Text("${currentIndex + 1}/${imageList.length}",
          //         style: TextStyle(
          //             color: Colors.white,
          //             fontSize: CommonTextStyles.TEXT_SIZE_15)),
          //   ),
          // ),
        ],
      ),
    );
  }

  ImageProvider _getImageProvider(index) {
    return CachedNetworkImageProvider(imageList[index].imageUrl ?? '');
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}
