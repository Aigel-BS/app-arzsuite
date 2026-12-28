package mx.org.centrolibanes.arzsuite

import androidx.lifecycle.lifecycleScope
import com.karlopay.sdk.KarloPaySdk
import com.karlopay.sdk.orders.domain.Order
import com.karlopay.sdk.orders.domain.OrderCustomer
import com.karlopay.sdk.orders.domain.OrderOperation
import com.karlopay.sdk.payments.domain.PaymentOutcome
import com.karlopay.sdk.payments.domain.PaymentPlan
import com.karlopay.sdk.payments.domain.PaymentResult
import com.karlopay.sdk.payments.domain.PaymentStatus
import com.karlopay.sdk.payments.domain.ThreeDSecureData
import com.karlopay.sdk.shared.config.KarloPayEnvironment
import com.karlopay.sdk.shared.config.KarloPaySdkConfig
import com.karlopay.sdk.shared.error.KarloPayError
import com.karlopay.sdk.wallet.domain.OtpPurpose
import com.karlopay.sdk.wallet.domain.SavedCard
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.launch

class MainActivity : FlutterFragmentActivity() {

    companion object {
        private const val CHANNEL_NAME = "mx.org.centrolibanes.arzsuite/karlopay_sdk"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                handleKarloPayCall(call, result)
            }
    }

    private fun handleKarloPayCall(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()

        lifecycleScope.launch {
            try {
                when (call.method) {
                    "initialize" -> {
                        val envStr = (args["environment"] as? String)?.lowercase() ?: "sandbox"
                        val env = if (envStr == "production") {
                            KarloPayEnvironment.PRODUCTION
                        } else {
                            KarloPayEnvironment.SANDBOX
                        }
                        KarloPaySdk.initialize(
                            KarloPaySdkConfig(
                                environment = env,
                                connectTimeoutMillis = 25_000L,
                                requestTimeoutMillis = 65_000L,
                            ),
                        )
                        result.success(mapOf("initialized" to true, "environment" to envStr))
                    }

                    "login" -> {
                        val email = args["email"] as? String ?: ""
                        val password = args["password"] as? String ?: ""
                        val session = KarloPaySdk.auth.login(email = email, password = password)
                        result.success(
                            mapOf(
                                "accessToken" to session.accessToken,
                                "expiresAt" to session.expiresAt.toString(),
                            ),
                        )
                    }

                    "createOrder" -> {
                        val total = (args["total"] as? Number)?.toDouble() ?: 0.0
                        val numberOfOrder = args["numberOfOrder"] as? String
                        val foreignId = args["foreignId"] as? String ?: "0"
                        val fullName = args["fullName"] as? String ?: "Socio"
                        val email = args["email"] as? String ?: "sistemas@centrolibanes.org.mx"
                        val phonesRaw = args["phoneNumbers"] as? List<*>
                        val phones = phonesRaw?.mapNotNull { it?.toString() }?.takeIf { it.isNotEmpty() }
                            ?: listOf("5500000000")
                        val description = args["description"] as? String ?: "Inscripción Centro Libanés"

                        val builder = Order.Builder()
                            .total(total)
                            .customer(
                                OrderCustomer(
                                    foreignId = foreignId,
                                    fullName = fullName,
                                    email = email,
                                    phoneNumbers = phones,
                                ),
                            )
                            .addOperation(OrderOperation(description, quantity = 1.0, price = total))
                        if (!numberOfOrder.isNullOrBlank()) {
                            builder.numberOfOrder(numberOfOrder)
                        }
                        val orderResult = KarloPaySdk.orders.create(builder.build())
                        result.success(
                            mapOf(
                                "orderId" to orderResult.orderId,
                                "paymentOptions" to orderResult.paymentOptions.map {
                                    mapOf("method" to it.method, "isActive" to it.isActive)
                                },
                            ),
                        )
                    }

                    "getOrderDetail" -> {
                        val orderId = (args["orderId"] as? Number)?.toLong()
                        val numberOfOrder = (args["numberOfOrder"] as? String)?.takeIf { it.isNotBlank() }
                        val detail = KarloPaySdk.orders.getDetail(
                            orderId = orderId,
                            numberOfOrder = numberOfOrder,
                        )
                        result.success(
                            mapOf(
                                "orderId" to detail.orderId,
                                "numberOfOrder" to detail.numberOfOrder,
                                "status" to detail.status,
                                "total" to detail.total,
                                "canPay" to detail.canPay,
                                "customerId" to detail.customerId,
                            ),
                        )
                    }

                    "hasSavedCards" -> {
                        val customerId = (args["customerId"] as? Number)?.toLong()
                        val phoneNumber = (args["phoneNumber"] as? String)?.takeIf { it.isNotBlank() }
                        val has = KarloPaySdk.wallet.hasSavedCards(
                            customerId = customerId,
                            phoneNumber = phoneNumber,
                        )
                        result.success(has)
                    }

                    "sendWalletOtp" -> {
                        val purpose = parseOtpPurpose(args["purpose"] as? String)
                        val customerId = (args["customerId"] as? Number)?.toLong()
                        val phoneNumber = (args["phoneNumber"] as? String)?.takeIf { it.isNotBlank() }
                        val lada = (args["lada"] as? String)?.takeIf { it.isNotBlank() }
                        val orderId = (args["orderId"] as? Number)?.toLong()
                        val otpRes = KarloPaySdk.wallet.sendOtp(
                            purpose = purpose,
                            customerId = customerId,
                            phoneNumber = phoneNumber,
                            lada = lada,
                            orderId = orderId,
                        )
                        result.success(
                            mapOf(
                                "expiresAt" to otpRes.expiresAt.toString(),
                                "expiresIn" to otpRes.expiresIn,
                                "purpose" to otpRes.purpose.wireValue,
                            ),
                        )
                    }

                    "validateWalletOtp" -> {
                        val code = args["code"] as? String ?: ""
                        val purpose = parseOtpPurpose(args["purpose"] as? String)
                        val customerId = (args["customerId"] as? Number)?.toLong()
                        val phoneNumber = (args["phoneNumber"] as? String)?.takeIf { it.isNotBlank() }
                        val orderId = (args["orderId"] as? Number)?.toLong()
                        val otpSession = KarloPaySdk.wallet.validateOtp(
                            code = code,
                            purpose = purpose,
                            customerId = customerId,
                            phoneNumber = phoneNumber,
                            orderId = orderId,
                        )
                        result.success(
                            mapOf(
                                "phoneWalletId" to otpSession.phoneWalletId,
                                "expiresAt" to otpSession.expiresAt.toString(),
                                "expiresIn" to otpSession.expiresIn,
                            ),
                        )
                    }

                    "listSavedCards" -> {
                        val cards = KarloPaySdk.wallet.listCards()
                        result.success(cards.map { serializeSavedCard(it) })
                    }

                    "saveCard" -> {
                        val saved = KarloPaySdk.wallet.saveCard(
                            number = args["number"] as? String ?: "",
                            securityCode = args["securityCode"] as? String ?: "",
                            expiryMonth = args["expiryMonth"] as? String ?: "",
                            expiryYear = args["expiryYear"] as? String ?: "",
                            cardHolder = args["cardHolder"] as? String ?: "",
                        )
                        result.success(serializeSavedCard(saved))
                    }

                    "deleteSavedCard" -> {
                        val savedCardId = (args["savedCardId"] as? Number)?.toLong() ?: 0L
                        val orderId = (args["orderId"] as? Number)?.toLong()
                        val del = KarloPaySdk.wallet.deleteCard(
                            savedCardId = savedCardId,
                            orderId = orderId,
                        )
                        result.success(
                            mapOf(
                                "deleted" to del.deleted,
                                "savedCardId" to del.savedCardId,
                            ),
                        )
                    }

                    "precalculate" -> {
                        val cardNumber = args["cardNumber"] as? String ?: ""
                        val plans = KarloPaySdk.payments.precalculate(cardNumber)
                        result.success(plans.map { serializePlan(it) })
                    }

                    "tokenize" -> {
                        val tok = KarloPaySdk.tokenization.tokenize(
                            cardHolder = args["cardHolder"] as? String ?: "",
                            securityCode = args["securityCode"] as? String ?: "",
                            expiryMonth = args["expiryMonth"] as? String ?: "",
                            expiryYear = args["expiryYear"] as? String ?: "",
                        )
                        result.success(mapOf("token" to tok.token))
                    }

                    "charge" -> {
                        val tokenPayment = args["tokenPayment"] as? String ?: ""
                        val outcome = KarloPaySdk.payments.charge(tokenPayment)
                        result.success(serializeOutcome(outcome))
                    }

                    "precalculateForSavedCard" -> {
                        val plans = KarloPaySdk.payments.precalculateForSavedCard(
                            methodPayment = args["methodPayment"] as? String ?: "visa",
                            formatPayment = args["formatPayment"] as? String ?: "credit",
                            bankFees = args["bankFees"] as? String ?: "prosa",
                        )
                        result.success(plans.map { serializePlan(it) })
                    }

                    "chargeWithSavedCard" -> {
                        val savedCardId = (args["savedCardId"] as? Number)?.toLong() ?: 0L
                        val tokenPayment = args["tokenPayment"] as? String ?: ""
                        val cardHolder = args["cardHolder"] as? String ?: "Titular"
                        val securityCode = (args["securityCode"] as? String)?.takeIf { it.isNotBlank() }
                        val outcome = KarloPaySdk.payments.chargeWithSavedCard(
                            savedCardId = savedCardId,
                            tokenPayment = tokenPayment,
                            cardHolder = cardHolder,
                            securityCode = securityCode,
                        )
                        result.success(serializeOutcome(outcome))
                    }

                    "getPaymentStatus" -> {
                        val paymentId = (args["paymentId"] as? Number)?.toLong() ?: 0L
                        val status = KarloPaySdk.payments.getPaymentStatus(paymentId)
                        result.success(serializePaymentStatus(status))
                    }

                    "continueAfter3DSMethodForm" -> {
                        val paymentId = (args["paymentId"] as? Number)?.toLong() ?: 0L
                        val status = KarloPaySdk.payments.continueAfter3DSMethodForm(paymentId)
                        result.success(serializePaymentStatus(status))
                    }

                    "awaitPaymentAfter3DS" -> {
                        val paymentId = (args["paymentId"] as? Number)?.toLong() ?: 0L
                        val payRes = KarloPaySdk.payments.awaitPaymentAfter3DS(paymentId)
                        result.success(serializePaymentResult(payRes))
                    }

                    else -> result.notImplemented()
                }
            } catch (e: KarloPayError) {
                val errCode = when (e) {
                    is KarloPayError.ConfigurationError -> "ConfigurationError"
                    is KarloPayError.ValidationError -> "ValidationError"
                    is KarloPayError.EncryptionError -> "EncryptionError"
                    is KarloPayError.NetworkError -> "NetworkError"
                    is KarloPayError.AuthenticationError -> "AuthenticationError"
                    is KarloPayError.ApiError -> "ApiError"
                    is KarloPayError.UnknownError -> "UnknownError"
                }
                val details = mutableMapOf<String, Any?>(
                    "requestId" to e.requestId,
                )
                if (e is KarloPayError.ApiError) {
                    details["httpCode"] = e.code
                }
                if (e is KarloPayError.EncryptionError) {
                    details["cryptoCode"] = e.code
                }
                result.error(errCode, e.message ?: errCode, details)
            } catch (t: Throwable) {
                result.error("UnknownError", t.message ?: "Error inesperado en KarloPay SDK", null)
            }
        }
    }

    private fun parseOtpPurpose(raw: String?): OtpPurpose {
        return if (raw?.lowercase() == "save_card") {
            OtpPurpose.SAVE_CARD
        } else {
            OtpPurpose.VERIFY
        }
    }

    private fun serializeSavedCard(card: SavedCard): Map<String, Any?> = mapOf(
        "id" to card.id,
        "lastFour" to card.lastFour,
        "paymentAggregator" to card.paymentAggregator,
        "methodPayment" to card.methodPayment,
        "formatPayment" to card.formatPayment,
        "bankFees" to card.bankFees,
    )

    private fun serializePlan(plan: PaymentPlan): Map<String, Any?> = mapOf(
        "tokenPayment" to plan.tokenPayment,
        "label" to plan.label,
        "methodPayment" to plan.methodPayment,
        "formatPayment" to plan.formatPayment,
        "months" to plan.months,
        "originalAmount" to plan.originalAmount,
        "totalCommissionToCustomer" to plan.totalCommissionToCustomer,
        "totalPayment" to plan.totalPayment,
        "paymentAggregator" to plan.paymentAggregator,
    )

    private fun serializePaymentResult(r: PaymentResult): Map<String, Any?> = mapOf(
        "paymentId" to r.paymentId,
        "orderId" to r.orderId,
        "status" to r.status,
        "authorizationCode" to r.authorizationCode,
        "total" to r.total,
        "savedCardId" to r.savedCardId,
        "paymentAggregator" to r.paymentAggregator,
        "messageError" to r.messageError,
    )

    private fun serializeThreeDS(tds: ThreeDSecureData?): Map<String, Any?>? {
        if (tds == null) return null
        return mapOf(
            "methodForm" to tds.methodForm,
            "secure3dTransId" to tds.secure3dTransId,
            "statusProcessPayment" to tds.statusProcessPayment,
            "params" to tds.params?.let {
                mapOf(
                    "acsURL" to it.acsURL,
                    "cReq" to it.cReq,
                    "threeDSSessionData" to it.threeDSSessionData,
                    "termURL" to it.termURL,
                )
            },
        )
    }

    private fun serializePaymentStatus(s: PaymentStatus): Map<String, Any?> = mapOf(
        "paymentId" to s.paymentId,
        "orderId" to s.orderId,
        "status" to s.status,
        "authorizationCode" to s.authorizationCode,
        "total" to s.total,
        "savedCardId" to s.savedCardId,
        "paymentAggregator" to s.paymentAggregator,
        "messageError" to s.messageError,
        "threeDSecure" to serializeThreeDS(s.threeDSecure),
    )

    private fun serializeOutcome(outcome: PaymentOutcome): Map<String, Any?> {
        return when (outcome) {
            is PaymentOutcome.Completed -> mapOf(
                "type" to "completed",
                "result" to serializePaymentResult(outcome.result),
            )
            is PaymentOutcome.Requires3DS -> mapOf(
                "type" to "requires3DS",
                "paymentId" to outcome.paymentId,
                "orderId" to outcome.orderId,
                "status" to outcome.status,
                "threeDSecure" to serializeThreeDS(outcome.threeDSecure),
            )
        }
    }
}
