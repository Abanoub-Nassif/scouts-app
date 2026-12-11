// Copyright 2013 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.videoplayer;

import static androidx.media3.common.Player.REPEAT_MODE_ALL;
import static androidx.media3.common.Player.REPEAT_MODE_OFF;

import android.content.Context;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.annotation.RestrictTo;
import androidx.annotation.VisibleForTesting;
import androidx.media3.common.AudioAttributes;
import androidx.media3.common.C;
import androidx.media3.common.MediaItem;
import androidx.media3.common.PlaybackParameters;
import androidx.media3.exoplayer.ExoPlayer;
import io.flutter.view.TextureRegistry;
import java.util.HashMap;
import java.util.Map;

final class VideoPlayer implements TextureRegistry.SurfaceProducer.Callback {
  /* scouts: diagnostics only, see createVideoPlayer(). Never true in a release build. */
  private static final boolean DEBUG_FRAME_COUNTERS = false;

  /**
   * scouts: the decoder's own numbers, read by the Dart page so it can print a diagnostic on screen
   * when no picture arrives. The size Flutter is told comes from the track header, before a frame is
   * decoded, so rendered == 0 with decoded > 0 is the only proof the picture never reached the
   * surface. Never throws: a diagnostic must not be able to break playback.
   */
  @NonNull
  Map<String, Object> frameCounters() {
    final Map<String, Object> out = new HashMap<>();
    try {
      androidx.media3.exoplayer.DecoderCounters c = exoPlayer.getVideoDecoderCounters();
      if (c == null) {
        out.put("available", false);
        return out;
      }
      c.ensureUpdated();
      out.put("available", true);
      out.put("decoded", c.queuedInputBufferCount);
      out.put("rendered", c.renderedOutputBufferCount);
      out.put("dropped", c.droppedBufferCount);
      out.put("skipped", c.skippedOutputBufferCount);
    } catch (Exception e) {
      out.put("available", false);
    }
    return out;
  }

  @NonNull private final ExoPlayerProvider exoPlayerProvider;
  @NonNull private final MediaItem mediaItem;
  @NonNull private final TextureRegistry.SurfaceProducer surfaceProducer;
  @NonNull private final VideoPlayerCallbacks videoPlayerEvents;
  @NonNull private final VideoPlayerOptions options;
  @NonNull private ExoPlayer exoPlayer;
  @Nullable private ExoPlayerState savedStateDuring;

  /**
   * Creates a video player.
   *
   * @param context application context.
   * @param events event callbacks.
   * @param surfaceProducer produces a texture to render to.
   * @param asset asset to play.
   * @param options options for playback.
   * @return a video player instance.
   */
  @NonNull
  static VideoPlayer create(
      @NonNull Context context,
      @NonNull VideoPlayerCallbacks events,
      @NonNull TextureRegistry.SurfaceProducer surfaceProducer,
      @NonNull VideoAsset asset,
      @NonNull VideoPlayerOptions options) {
    return new VideoPlayer(
        () -> {
          ExoPlayer.Builder builder =
              new ExoPlayer.Builder(
                      context,
                      // scouts: if the hardware decoder fails, retry with another (software) decoder
                      new androidx.media3.exoplayer.DefaultRenderersFactory(context)
                          .setEnableDecoderFallback(true)
                          .setExtensionRendererMode(
                              androidx.media3.exoplayer.DefaultRenderersFactory.EXTENSION_RENDERER_MODE_OFF))
                  // scouts: start after ~1s of data, keep loading ahead up to 60s (like a streaming app)
                  .setLoadControl(
                      new androidx.media3.exoplayer.DefaultLoadControl.Builder()
                          .setBufferDurationsMs(15000, 60000, 1000, 2500)
                          .build())
                  .setMediaSourceFactory(asset.getMediaSourceFactory(context));
          return builder.build();
        },
        events,
        surfaceProducer,
        asset.getMediaItem(),
        options);
  }

  /** A closure-compatible signature since {@link java.util.function.Supplier} is API level 24. */
  interface ExoPlayerProvider {
    /**
     * Returns a new {@link ExoPlayer}.
     *
     * @return new instance.
     */
    ExoPlayer get();
  }

  @VisibleForTesting
  VideoPlayer(
      @NonNull ExoPlayerProvider exoPlayerProvider,
      @NonNull VideoPlayerCallbacks events,
      @NonNull TextureRegistry.SurfaceProducer surfaceProducer,
      @NonNull MediaItem mediaItem,
      @NonNull VideoPlayerOptions options) {
    this.exoPlayerProvider = exoPlayerProvider;
    this.videoPlayerEvents = events;
    this.surfaceProducer = surfaceProducer;
    this.mediaItem = mediaItem;
    this.options = options;
    this.exoPlayer = createVideoPlayer();
    surfaceProducer.setCallback(this);
  }

  @RestrictTo(RestrictTo.Scope.LIBRARY)
  // TODO(matanlurey): https://github.com/flutter/flutter/issues/155131.
  @SuppressWarnings({"deprecation", "removal"})
  public void onSurfaceCreated() {
    if (savedStateDuring != null) {
      exoPlayer = createVideoPlayer();
      savedStateDuring.restore(exoPlayer);
      savedStateDuring = null;
    }
  }

  @RestrictTo(RestrictTo.Scope.LIBRARY)
  public void onSurfaceDestroyed() {
    // Intentionally do not call pause/stop here, because the surface has already been released
    // at this point (see https://github.com/flutter/flutter/issues/156451).
    savedStateDuring = ExoPlayerState.save(exoPlayer);
    exoPlayer.release();
  }

  private ExoPlayer createVideoPlayer() {
    ExoPlayer exoPlayer = exoPlayerProvider.get();
    exoPlayer.setMediaItem(mediaItem);
    exoPlayer.prepare();

    exoPlayer.setVideoSurface(surfaceProducer.getSurface());

    /* scouts: a picture that never reaches the screen (black frame, audio playing, no exception)
       cannot be told apart from a renderer problem from Dart, because the size Flutter is told
       comes from the track header, before any frame is decoded. These counters are the decoder's
       own word: renderedOutputBufferCount 0 with a non-zero input count means the decoder never
       handed a frame to the surface. Off in every shipping build; flip to true only to diagnose.
       Read it with: adb logcat -s VPDBG */
    if (DEBUG_FRAME_COUNTERS) {
      exoPlayer.addAnalyticsListener(new androidx.media3.exoplayer.util.EventLogger());
      exoPlayer.addListener(
          new androidx.media3.common.Player.Listener() {
            @Override
            public void onIsPlayingChanged(boolean isPlaying) {
              if (!isPlaying) {
                return;
              }
              new android.os.Handler(android.os.Looper.getMainLooper())
                  .postDelayed(
                      () -> {
                        androidx.media3.exoplayer.DecoderCounters c =
                            exoPlayer.getVideoDecoderCounters();
                        if (c == null) {
                          android.util.Log.i("VPDBG", "no video decoder counters");
                          return;
                        }
                        c.ensureUpdated();
                        android.util.Log.i(
                            "VPDBG",
                            "rendered="
                                + c.renderedOutputBufferCount
                                + " dropped="
                                + c.droppedBufferCount
                                + " skipped="
                                + c.skippedOutputBufferCount
                                + " decoded="
                                + c.queuedInputBufferCount);
                      },
                      3000);
            }
          });
    }

    boolean wasInitialized = savedStateDuring != null;
    exoPlayer.addListener(new ExoPlayerEventListener(exoPlayer, videoPlayerEvents, wasInitialized));
    setAudioAttributes(exoPlayer, options.mixWithOthers);

    return exoPlayer;
  }

  void sendBufferingUpdate() {
    videoPlayerEvents.onBufferingUpdate(exoPlayer.getBufferedPosition());
  }

  private static void setAudioAttributes(ExoPlayer exoPlayer, boolean isMixMode) {
    exoPlayer.setAudioAttributes(
        new AudioAttributes.Builder().setContentType(C.AUDIO_CONTENT_TYPE_MOVIE).build(),
        !isMixMode);
  }

  void play() {
    exoPlayer.play();
  }

  void pause() {
    exoPlayer.pause();
  }

  void setLooping(boolean value) {
    exoPlayer.setRepeatMode(value ? REPEAT_MODE_ALL : REPEAT_MODE_OFF);
  }

  void setVolume(double value) {
    float bracketedValue = (float) Math.max(0.0, Math.min(1.0, value));
    exoPlayer.setVolume(bracketedValue);
  }

  void setPlaybackSpeed(double value) {
    // We do not need to consider pitch and skipSilence for now as we do not handle them and
    // therefore never diverge from the default values.
    final PlaybackParameters playbackParameters = new PlaybackParameters(((float) value));

    exoPlayer.setPlaybackParameters(playbackParameters);
  }

  void seekTo(int location) {
    exoPlayer.seekTo(location);
  }

  long getPosition() {
    return exoPlayer.getCurrentPosition();
  }

  void dispose() {
    exoPlayer.release();
    surfaceProducer.release();

    // TODO(matanlurey): Remove when embedder no longer calls-back once released.
    // https://github.com/flutter/flutter/issues/156434.
    surfaceProducer.setCallback(null);
  }
}
