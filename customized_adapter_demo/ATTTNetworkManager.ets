import { CSJCustomPrivacyController, MediationConfigBuilder } from '@csj/openadsdk'

class ATTTNetworkManager {
  mController?: CSJCustomPrivacyController;
  mShowNotify: boolean = true
  mMediationConfigBuilder?: MediationConfigBuilder;

  public setCustomController(controller: CSJCustomPrivacyController): ATTTNetworkManager {
    this.mController = controller;
    return this;
  }

  public setAllowShowNotify(showNotify: boolean): ATTTNetworkManager {
    this.mShowNotify = showNotify;
    return this;
  }

  public setMediationConfigBuilder(mediationConfigBuilder: MediationConfigBuilder): ATTTNetworkManager {
    this.mMediationConfigBuilder = mediationConfigBuilder;
    return this;
  }
}

let networkManager = new ATTTNetworkManager()

export { networkManager as ATTTNetworkManager }
