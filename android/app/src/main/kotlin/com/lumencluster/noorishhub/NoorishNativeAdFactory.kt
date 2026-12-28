package com.lumencluster.noorishhub

import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.graphics.Typeface
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import android.view.ViewGroup
import com.google.android.gms.ads.nativead.MediaView
import com.google.android.gms.ads.nativead.NativeAd
import com.google.android.gms.ads.nativead.NativeAdView
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin.NativeAdFactory

class NoorishNativeAdFactory(
    private val inflater: LayoutInflater,
) : NativeAdFactory {
    override fun createNativeAd(
        nativeAd: NativeAd,
        customOptions: Map<String, Any>?,
    ): NativeAdView {
        val context = inflater.context
        val cardBackground = GradientDrawable().apply {
            setColor(Color.WHITE)
            cornerRadius = dp(16).toFloat()
        }
        val adView = NativeAdView(context).apply {
            background = cardBackground
            clipToOutline = true
        }
        val row = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(10), dp(12), dp(10))
            setBackgroundColor(Color.WHITE)
        }

        // AdMob requires the MediaView to be at least 120x120dp to render
        // video creatives; smaller sizes log "MediaView is too small for video".
        val mediaView = MediaView(context).apply {
            layoutParams = LinearLayout.LayoutParams(dp(120), dp(120))
        }
        row.addView(mediaView)

        val content = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), 0, 0, 0)
            layoutParams = LinearLayout.LayoutParams(0, dp(122), 1f)
        }

        val sponsor = TextView(context).apply {
            text = "SPONSORED · AD"
            textSize = 9f
            setTextColor(Color.rgb(100, 116, 139))
            letterSpacing = 0.06f
        }
        content.addView(sponsor)

        val headline = TextView(context).apply {
            textSize = 14f
            setTextColor(Color.rgb(21, 39, 27))
            setTypeface(typeface, Typeface.BOLD)
            maxLines = 2
            ellipsize = android.text.TextUtils.TruncateAt.END
        }
        content.addView(headline, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dp(4) })

        val body = TextView(context).apply {
            textSize = 11f
            setTextColor(Color.rgb(100, 116, 139))
            maxLines = 2
            ellipsize = android.text.TextUtils.TruncateAt.END
        }
        content.addView(body, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply { topMargin = dp(3) })

        val cta = Button(context).apply {
            isAllCaps = false
            textSize = 11f
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.rgb(21, 39, 27))
            minHeight = dp(32)
            minimumHeight = dp(32)
            setPadding(dp(14), 0, dp(14), 0)
        }
        content.addView(cta, LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.WRAP_CONTENT,
            dp(34),
        ).apply { topMargin = dp(7) })
        row.addView(content)
        adView.addView(
            row,
            ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            ),
        )

        adView.mediaView = mediaView
        adView.headlineView = headline
        adView.bodyView = body
        adView.callToActionView = cta

        headline.text = nativeAd.headline
        if (nativeAd.body.isNullOrBlank()) {
            body.visibility = View.GONE
        } else {
            body.text = nativeAd.body
            body.visibility = View.VISIBLE
        }
        if (nativeAd.callToAction.isNullOrBlank()) {
            cta.visibility = View.GONE
        } else {
            cta.text = nativeAd.callToAction
            cta.visibility = View.VISIBLE
        }
        mediaView.mediaContent = nativeAd.mediaContent

        if (nativeAd.mediaContent == null && nativeAd.icon != null) {
            val icon = ImageView(context).apply {
                setImageDrawable(nativeAd.icon?.drawable)
                scaleType = ImageView.ScaleType.CENTER_CROP
                layoutParams = LinearLayout.LayoutParams(dp(88), dp(88))
            }
            row.removeView(mediaView)
            row.addView(icon, 0)
            adView.iconView = icon
        }

        adView.setNativeAd(nativeAd)
        return adView
    }

    private fun dp(value: Int): Int =
        (value * inflater.context.resources.displayMetrics.density).toInt()
}
