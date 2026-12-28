package cn.com.omnimind.bot.media

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import cn.com.omnimind.baselib.account.AccountApiException
import cn.com.omnimind.baselib.account.AccountCredentialStorageException
import cn.com.omnimind.baselib.account.AccountNotAuthenticatedException
import cn.com.omnimind.baselib.account.AiAccessMode
import cn.com.omnimind.baselib.account.AiRequestAccess
import cn.com.omnimind.baselib.account.OmniAccount
import java.io.ByteArrayOutputStream
import java.io.IOException
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import okhttp3.Call
import okhttp3.Callback
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.Request
import okhttp3.Response

internal data class PlatformGatewayCredentials(
    val gatewayBaseUrl: String,
    val bearerToken: String,
)

internal data class PlatformGatewayError(
    val code: String?,
    val message: String?,
)

internal class PlatformGatewayException(
    val statusCode: Int?,
    val errorCode: String?,
    message: String,
    cause: Throwable? = null,
) : IllegalStateException(message, cause)

/** Executes an official gateway request and refreshes the account token once on 401. */
internal class PlatformMediaGatewayExecutor(
    private val executeRequest: suspend (Request) -> Response,
    private val accessProvider: () -> AiRequestAccess = OmniAccount::currentAiRequestAccess,
    private val refreshSession: suspend () -> Unit = {
        OmniAccount.repository().refreshSession()
    },
) {
    suspend fun execute(requestFactory: (PlatformGatewayCredentials) -> Request): Response {
        val first = executeRequest(requestFactory(requireCredentials(accessProvider())))
        if (first.code != 401) {
            return first
        }
        first.close()
        try {
            refreshSession()
        } catch (error: CancellationException) {
            throw error
        } catch (error: Throwable) {
            throw refreshFailure(error)
        }
        return executeRequest(requestFactory(requireCredentials(accessProvider())))
    }

    private fun refreshFailure(error: Throwable): PlatformGatewayException {
        val sessionIsInvalid = error is AccountNotAuthenticatedException ||
            (error is AccountApiException && (
                error.statusCode == 401 ||
                    error.errorCode.equals("invalid_refresh_token", ignoreCase = true)
                ))
        if (sessionIsInvalid) {
            return PlatformGatewayException(
                statusCode = 401,
                errorCode = "invalid_access_token",
                message = t("登录状态已失效，请重新登录", "Your sign-in has expired. Sign in again"),
                cause = error,
            )
        }
        if (error is AccountCredentialStorageException) {
            return PlatformGatewayException(
                statusCode = null,
                errorCode = "account_credential_storage_unavailable",
                message = t("登录凭证暂时无法读取，请重启应用后重试", "Cannot read the sign-in credentials right now. Restart the app and try again"),
                cause = error,
            )
        }
        return PlatformGatewayException(
            statusCode = null,
            errorCode = "account_refresh_failed",
            message = t("登录状态暂时无法验证，请检查网络后重试", "Cannot verify the sign-in status right now. Check the network and try again"),
            cause = error,
        )
    }

    private fun requireCredentials(access: AiRequestAccess): PlatformGatewayCredentials {
        if (access.mode != AiAccessMode.PLATFORM || !access.usesPlatform) {
            throw PlatformGatewayException(
                statusCode = null,
                errorCode = "platform_unavailable",
                message = access.unavailableReason ?: t("平台 AI 当前不可用", "Platform AI is currently unavailable"),
            )
        }
        val gateway = access.platformGatewayUrl?.trim()?.trimEnd('/').orEmpty()
        val parsed = gateway.toHttpUrlOrNull()
        if (parsed == null || !parsed.isHttps) {
            throw PlatformGatewayException(
                statusCode = null,
                errorCode = "invalid_gateway_url",
                message = t("官方 AI 网关地址无效", "The official AI gateway address is invalid"),
            )
        }
        val token = access.bearerToken?.trim().orEmpty()
        if (token.isEmpty()) {
            throw PlatformGatewayException(
                statusCode = 401,
                errorCode = "invalid_access_token",
                message = t("登录状态已失效，请重新登录", "Your sign-in has expired. Sign in again"),
            )
        }
        return PlatformGatewayCredentials(gateway, token)
    }
}

internal object PlatformMediaProtocol {
    private val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
    }

    fun endpoint(credentials: PlatformGatewayCredentials, path: String): String {
        require(path.startsWith('/')) { "gateway path must start with /" }
        return credentials.gatewayBaseUrl + path
    }

    fun parseErrorEnvelope(bytes: ByteArray): PlatformGatewayError? {
        if (bytes.isEmpty()) return null
        val text = bytes.toString(Charsets.UTF_8).trim()
        if (!text.startsWith('{')) return null
        val root = runCatching { json.parseToJsonElement(text).jsonObject }.getOrNull()
            ?: return null
        val error = root["error"]
        if (error == null) {
            val success = (root["success"] as? JsonPrimitive)?.booleanOrNull
            if (success != false) return null
            return PlatformGatewayError(
                code = root["code"].primitiveContent(),
                message = root["message"].primitiveContent(),
            )
        }
        return when (error) {
            is JsonObject -> PlatformGatewayError(
                code = error["code"].primitiveContent(),
                message = error["message"].primitiveContent(),
            )
            is JsonPrimitive -> PlatformGatewayError(
                code = null,
                message = error.contentOrNull,
            )
            else -> PlatformGatewayError(code = null, message = null)
        }
    }

    fun requireSuccessfulResponse(statusCode: Int, bytes: ByteArray) {
        val error = parseErrorEnvelope(bytes)
        if (statusCode in 200..299 && error == null) {
            return
        }
        val code = error?.code?.trim()?.takeIf(String::isNotEmpty)
        throw PlatformGatewayException(
            statusCode = statusCode,
            errorCode = code,
            message = userMessage(statusCode, code),
        )
    }

    fun readBodyLimited(response: Response, maxBytes: Long): ByteArray {
        require(maxBytes > 0) { "maxBytes must be positive" }
        val body = response.body ?: return ByteArray(0)
        val declared = body.contentLength()
        if (declared > maxBytes) {
            throw responseTooLarge(maxBytes)
        }
        body.byteStream().use { input ->
            val output = ByteArrayOutputStream(
                declared.takeIf { it in 1..Int.MAX_VALUE.toLong() }?.toInt() ?: 8192
            )
            val buffer = ByteArray(8192)
            var total = 0L
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                total += count
                if (total > maxBytes) {
                    throw responseTooLarge(maxBytes)
                }
                output.write(buffer, 0, count)
            }
            return output.toByteArray()
        }
    }

    private fun userMessage(statusCode: Int, code: String?): String {
        stableUserMessageForErrorCode(code)?.let { return it }
        return when (code?.lowercase()) {
            "invalid_access_token" -> t("登录状态已失效，请重新登录", "Your sign-in has expired. Sign in again")
            "account_credential_storage_unavailable" -> t("登录凭证暂时无法读取，请重启应用后重试", "Cannot read the sign-in credentials right now. Restart the app and try again")
            "account_refresh_failed" -> t("登录状态暂时无法验证，请检查网络后重试", "Cannot verify the sign-in status right now. Check the network and try again")
            "access_denied" -> t("当前官方模型或接口不可用", "The current official model or API is unavailable")
            else -> when (statusCode) {
                401 -> t("登录状态已失效，请重新登录", "Your sign-in has expired. Sign in again")
                403 -> t("当前官方模型或接口不可用", "The current official model or API is unavailable")
                413 -> t("媒体文件过大，请缩小后重试", "The media file is too large. Make it smaller and try again")
                429 -> t("请求过于频繁，请稍后重试", "Too many requests. Try again later")
                in 400..499 -> t("官方 AI 请求参数无效", "Invalid official AI request parameters")
                else -> t("官方 AI 服务暂时不可用，请稍后重试", "The official AI service is temporarily unavailable. Try again later")
            }
        }
    }

    fun stableUserMessageForErrorCode(code: String?): String? =
        when (code?.trim()?.lowercase()) {
            "insufficient_energy", "insufficient_quota", "insufficient_platform_quota",
            "quota_exceeded", "quota_exhausted" ->
                t("平台额度不足，请充值或切换 BYOK", "The platform quota is used up. Top up or switch to BYOK")
            "quota_service_unavailable", "platform_quota_service_unavailable" ->
                t("平台额度服务暂时不可用，请稍后重试", "The platform quota service is temporarily unavailable. Try again later")
            "platform_pricing_unavailable", "platform_model_pricing_unavailable" ->
                t("平台计费配置暂时不可用，请稍后重试", "The platform billing configuration is temporarily unavailable. Try again later")
            "platform_model_service_unavailable" ->
                t("官方模型服务暂时不可用，请稍后重试", "The official model service is temporarily unavailable. Try again later")
            else -> null
        }

    private fun responseTooLarge(maxBytes: Long): PlatformGatewayException =
        PlatformGatewayException(
            statusCode = null,
            errorCode = "response_too_large",
            message = t("官方 AI 返回的媒体文件过大（上限 ${maxBytes / (1024 * 1024)} MB）", "The media file returned by the official AI is too large (limit ${maxBytes / (1024 * 1024)} MB)"),
        )

    private fun kotlinx.serialization.json.JsonElement?.primitiveContent(): String? =
        runCatching { this?.jsonPrimitive?.contentOrNull }.getOrNull()
}

internal suspend fun Call.awaitResponse(): Response =
    suspendCancellableCoroutine { continuation ->
        continuation.invokeOnCancellation { cancel() }
        enqueue(object : Callback {
            override fun onFailure(call: Call, error: IOException) {
                if (!continuation.isCompleted) {
                    continuation.resumeWithException(error)
                }
            }

            override fun onResponse(call: Call, response: Response) {
                if (continuation.isCompleted) {
                    response.close()
                } else {
                    continuation.resume(response)
                }
            }
        })
    }

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
