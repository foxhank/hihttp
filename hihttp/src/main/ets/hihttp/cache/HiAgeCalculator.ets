// RFC 9111 4.2.3 current_age 计算，全部以秒为单位：
// received_age = max(0, (response_time - date_value) / 1000, age_value)
// current_age = received_age + response_delay + resident_delay
export class HiAgeCalculator {
  static computeAge(
    sentRequestAtMillis: number,
    receivedResponseAtMillis: number,
    now: number,
    dateHeaderValue: number,
    ageHeaderSeconds: number
  ): number {
    let apparentReceivedAge: number = 0;
    if (dateHeaderValue !== -1) {
      apparentReceivedAge = Math.max(0, (receivedResponseAtMillis - dateHeaderValue) / 1000);
    }
    // Age 响应头（秒）与按 Date 推算的年龄取较大者
    const receivedAge: number = Math.max(apparentReceivedAge, ageHeaderSeconds > 0 ? ageHeaderSeconds : 0);

    // 响应传输耗时与本地驻留耗时均为毫秒差，换算为秒
    const responseDuration: number = (receivedResponseAtMillis - sentRequestAtMillis) / 1000;
    const residentDuration: number = (now - receivedResponseAtMillis) / 1000;
    const currentAge: number = receivedAge + responseDuration + residentDuration;

    return Math.max(0, currentAge);
  }
}
