package cn.com.omnimind.bot.assistant

import android.Manifest
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.provider.Settings
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import cn.com.omnimind.baselib.i18n.AppLocaleManager
import cn.com.omnimind.baselib.llm.SceneVoiceConfigStore
import cn.com.omnimind.bot.R
import cn.com.omnimind.bot.util.TaskCompletionNavigator
import cn.com.omnimind.bot.voice.SceneVoicePlaybackManager
import cn.com.omnimind.bot.voice.SpeechInputController
import cn.com.omnimind.bot.voice.SpeechProviderException
import cn.com.omnimind.bot.voice.SpeechProviders
import cn.com.omnimind.bot.voice.recordChatSpeech
import cn.com.omnimind.bot.webchat.AgentRunService
import cn.com.omnimind.bot.webchat.ConversationDomainService
import cn.com.omnimind.bot.webchat.RealtimeHub
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.launch
import java.util.UUID

/** Compact voice turn: listen, send through the shared run service, show and speak the reply. */
class AssistantActivity : ComponentActivity() {
    private val keyguard by lazy { getSystemService(KeyguardManager::class.java) }
    private val conversations by lazy { ConversationDomainService(applicationContext) }
    private val playback by lazy { SceneVoicePlaybackManager(applicationContext) }
    private val speech by lazy {
        SpeechInputController(
            lifecycleScope,
            resolveProvider = {
                SpeechProviders.find(SceneVoiceConfigStore.getConfig().speechRecognitionProviderId.orEmpty())
                    ?.recognition ?: throw SpeechProviderException("configuration", "speech input is not set up")
            },
            capture = { finish ->
                val endpoint = SpeechEndpointDetector()
                recordChatSpeech(finish).onEach { if (endpoint.accept(it)) runOnUiThread(::finishListening) }
            },
        )
    }
    private val permission = registerForActivityResult(ActivityResultContracts.RequestPermission()) {
        if (it) begin() else show(R.string.assistant_microphone, R.string.assistant_open_settings) {
            startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    .setData(android.net.Uri.fromParts("package", packageName, null)),
            )
        }
    }
    private lateinit var status: TextView
    private lateinit var reply: TextView
    private lateinit var action: Button
    private lateinit var openChat: Button
    private val content by lazy {
        AssistantContent(
            isLocked = { keyguard.isKeyguardLocked },
            setText = { reply.text = it },
            speak = ::speak,
            setOpenChatVisible = { openChat.visibility = if (it) Button.VISIBLE else Button.GONE },
            setShowWhenLocked = ::setShowWhenLocked,
        )
    }
    private var utteranceId = ""
    private var conversationId: Long? = null
    private var busy = false
    private var awaitingUnlock = false
    private var listenRequested = false

    override fun attachBaseContext(newBase: Context?) {
        super.attachBaseContext(newBase?.let(AppLocaleManager::localizedContext))
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(createContent())
        listenRequested = AssistantLaunch.consume(intent)
        begin()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val authorized = AssistantLaunch.consume(intent)
        if (busy) return
        listenRequested = authorized
        begin()
    }

    override fun onStop() {
        super.onStop()
        // A running turn continues in its conversation; the microphone and speech never do.
        if (busy) speech.cancel()
        playback.stop(null)
        if (awaitingUnlock || !keyguard.isKeyguardLocked) return
        // Never keep an earlier reply that could reappear over the lock screen.
        finish()
    }

    override fun onDestroy() {
        speech.cancel()
        playback.release()
        super.onDestroy()
    }

    private fun gate() = assistantGate(
        selected = AssistantInteractionService.isSelected(this),
        locked = keyguard.isKeyguardLocked,
        listenRequested = listenRequested,
        microphone = checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED,
    )

    private fun begin() {
        val gate = gate()
        // Only the unlock hint may appear over the lock screen.
        awaitingUnlock = gate == AssistantGate.LOCKED
        content.setAwaitingUnlock(awaitingUnlock)
        when (gate) {
            AssistantGate.NOT_SELECTED -> show(R.string.assistant_not_selected, R.string.assistant_open_settings) {
                startActivity(Intent(Settings.ACTION_VOICE_INPUT_SETTINGS))
            }
            AssistantGate.LOCKED -> show(R.string.assistant_locked, R.string.assistant_unlock, ::unlock)
            AssistantGate.NEEDS_TAP -> show(null, R.string.assistant_tap_to_speak, ::beginListening)
            AssistantGate.NEEDS_MICROPHONE -> {
                show(R.string.assistant_microphone, R.string.assistant_allow) { requestMicrophone() }
                requestMicrophone()
            }
            AssistantGate.READY -> listen()
        }
    }

    /** For taps only: any other launch must come from the assistant session. */
    private fun beginListening() {
        listenRequested = true
        begin()
    }

    private fun requestMicrophone() = permission.launch(Manifest.permission.RECORD_AUDIO)

    private fun unlock() {
        keyguard.requestDismissKeyguard(this, object : KeyguardManager.KeyguardDismissCallback() {
            override fun onDismissSucceeded() = begin()
        })
    }

    private fun finishListening() {
        if (speech.finish(utteranceId)) show(R.string.assistant_transcribing)
    }

    private fun listen() {
        playback.stop(null)
        busy = true
        utteranceId = UUID.randomUUID().toString()
        show(R.string.assistant_listening, R.string.assistant_done, ::finishListening)
        lifecycleScope.launch {
            try {
                val text = speech.start(utteranceId).await().trim()
                if (text.isEmpty()) return@launch retry(R.string.assistant_no_speech)
                if (gate() != AssistantGate.READY) return@launch begin()
                send(text)
            } catch (error: CancellationException) {
                retry(R.string.assistant_no_speech)
                throw error
            } catch (error: SpeechProviderException) {
                retry(if (error.code == "configuration") R.string.assistant_speech_setup else R.string.assistant_error)
            } catch (_: Exception) {
                retry(R.string.assistant_error)
            } finally {
                busy = false
            }
        }
    }

    private suspend fun send(text: String) {
        show(R.string.assistant_working)
        content.update(text)
        val id = conversationId ?: (
            createAssistantConversation(conversations, text)["id"] as Number
            ).toLong().also { conversationId = it }
        val events = lifecycleScope.launch(start = CoroutineStart.UNDISPATCHED) {
            RealtimeHub.stream().collect { event ->
                if ((event.data["conversationId"] as? Number)?.toLong() != id) return@collect
                when (val update = assistantRunUpdate(event)) {
                    is AssistantRunUpdate.Reply -> content.update(update.text)
                    AssistantRunUpdate.ApprovalRequired -> show(R.string.assistant_approval)
                    AssistantRunUpdate.Completed -> {
                        complete(id)
                        throw CancellationException()
                    }
                    is AssistantRunUpdate.Failed -> {
                        fail(update.message)
                        throw CancellationException()
                    }
                    null -> Unit
                }
            }
        }
        content.follow(events)
        try {
            startAssistantRun(AgentRunService.getInstance(this), id, text)
        } catch (error: CancellationException) {
            events.cancel()
            throw error
        } catch (error: Exception) {
            // The error event of the run may have reported it already.
            if (!events.isActive) return
            events.cancel()
            fail(error.message)
        }
    }

    private suspend fun complete(id: Long) {
        val text = latestReply(conversations.listConversationMessages(id, "agent")).orEmpty()
        if (!content.canShow) return finish()
        content.announce(text)
        show(null, R.string.assistant_retry, ::beginListening)
    }

    private fun fail(message: String?) {
        content.announce(message.orEmpty())
        retry(R.string.assistant_error)
    }

    private fun speak(text: String) {
        if (!lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED)) return
        playback.speakText(UUID.randomUUID().toString(), text, enqueue = false, preferStreaming = true)
    }

    @Suppress("UNCHECKED_CAST")
    private fun latestReply(messages: Any?): String? =
        latestAssistantReply(messages as? List<Map<String, Any?>> ?: emptyList()).ifEmpty { null }

    private fun retry(message: Int) = show(message, R.string.assistant_retry, ::beginListening)

    private fun show(message: Int?, label: Int? = null, onClick: () -> Unit = {}) {
        status.text = message?.let(::getString).orEmpty()
        action.visibility = if (label == null) Button.GONE else Button.VISIBLE
        label?.let(action::setText)
        action.setOnClickListener { onClick() }
    }

    private fun createContent(): LinearLayout {
        val density = resources.displayMetrics.density
        val pad = (20 * density).toInt()
        val night = resources.configuration.isNightModeActiveCompat()
        val foreground = if (night) 0xFFF2F2F2.toInt() else 0xFF1A1A1A.toInt()
        fun text(size: Float) = TextView(this).apply {
            textSize = size
            setTextColor(foreground)
        }
        status = text(18f).apply { accessibilityLiveRegion = TextView.ACCESSIBILITY_LIVE_REGION_POLITE }
        reply = text(16f).apply { setOnClickListener { openChat() } }
        action = Button(this)
        openChat = Button(this).apply {
            setText(R.string.assistant_open_chat)
            visibility = Button.GONE
            setOnClickListener { openChat() }
        }
        val sheet = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            isClickable = true
            setPadding(pad, pad, pad, pad * 2)
            background = GradientDrawable().apply {
                setColor(if (night) 0xFF1E1E1E.toInt() else 0xFFFFFFFF.toInt())
                val radius = 24 * density
                cornerRadii = floatArrayOf(radius, radius, radius, radius, 0f, 0f, 0f, 0f)
            }
            addView(status)
            addView(
                ScrollView(context).apply { addView(reply) },
                LinearLayout.LayoutParams(MATCH_PARENT, (160 * density).toInt()),
            )
            addView(LinearLayout(context).apply {
                gravity = Gravity.END
                addView(openChat)
                addView(action)
            })
        }
        return LinearLayout(this).apply {
            gravity = Gravity.BOTTOM
            setOnClickListener { finish() }
            addView(sheet, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        }
    }

    private fun android.content.res.Configuration.isNightModeActiveCompat() =
        uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK ==
            android.content.res.Configuration.UI_MODE_NIGHT_YES

    private fun openChat() {
        val id = conversationId?.takeIf { content.canShow } ?: return
        TaskCompletionNavigator.navigateToMainRoute(
            this, TaskCompletionNavigator.buildChatRoute(id, "agent"), needClear = false,
        )
        finish()
    }
}
