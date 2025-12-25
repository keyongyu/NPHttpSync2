cmake_minimum_required(VERSION 3.13)

# Define the library name here.
project(appmodules)

# This file includes all the necessary to let you build your React Native application
include(${REACT_ANDROID_DIR}/cmake-utils/ReactNative-application.cmake)


find_package(op-engineering_op-sqlite REQUIRED CONFIG)

target_link_libraries ( ${CMAKE_PROJECT_NAME}
        ${LOG_LIB}
        android
        op-engineering_op-sqlite::op-sqlite
)

## Link all libraries together
#target_link_libraries(
#        ${PACKAGE_NAME}
#        ${LOG_LIB}
#        android
#        op-engineering_op-sqlite::op-sqlite
#)

# Define where the additional source code lives. We need to crawl back the jni, main, src, app, android folders
target_sources(${CMAKE_PROJECT_NAME} PRIVATE
        ../../../../../shared_cxx/NativeNPSyncModule.cpp
        ../../../../../shared_cxx/R3_Log.cpp
        ../../../../../shared_cxx/HttpComm/Comm2.cpp
        ../../../../../shared_cxx/FileSystem.cpp
        OnLoad.cpp
   )

# Define where CMake can find the additional header files. We need to crawl back the jni, main, src, app, android folders
target_include_directories(${CMAKE_PROJECT_NAME} PUBLIC ../../../../../shared_cxx)