# The network that tells how near everything is

`DepthThings.mlmodelc` is Depth Anything V2 (Small) by Lihe Yang, Bingyi Kang,
Zilong Huang, Zhen Zhao, Xiaogang Xu, Jiashi Feng and Hengshuang Zhao
(https://github.com/DepthAnything/Depth-Anything-V2), in the Core ML version
Apple made of it
(https://huggingface.co/apple/coreml-depth-anything-v2-small,
`DepthAnythingV2SmallF16P6.mlpackage`). Both are under the Apache License 2.0,
in `LICENSE` beside this file. Nothing in it was changed; it was only
compiled for iPhones and given another name:

    xcrun coremlcompiler compile DepthThings.mlpackage . --platform ios --deployment-target 17.0

The larger versions of the same network are not free for a game to use. Don't
put one of those in its place.
