package com.iarash.planact

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** No account can be admitted until official, scope-compatible personal identity is verified. */
internal object GoogleDriveProviderBridge {
    const val CHANNEL = "planact/cloud-google-drive"
    private val operations = setOf("connect", "disconnect", "list", "upload", "download", "publish", "delete")

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in operations) {
            result.notImplemented()
            return
        }
        if (call.method == "connect") {
            if (call.arguments != null) {
                result.error("invalidData", "Connection arguments are not accepted", null)
            } else {
                // about.user.permissionId identifies a Drive user, not personal eligibility.
                // AuthorizationResult supplies no verified OIDC hosted-domain assertion.
                result.error("personalEligibilityUnavailable", "Personal account eligibility cannot be verified with the approved authorization flow", null)
            }
        } else {
            // Deliberately do not deserialize paths, tokens, account claims or caller consent.
            // No trusted account was issued, so no remote or credential action is authorized.
            result.error("authorization", "A verified personal account connection is required", null)
        }
    }
}
