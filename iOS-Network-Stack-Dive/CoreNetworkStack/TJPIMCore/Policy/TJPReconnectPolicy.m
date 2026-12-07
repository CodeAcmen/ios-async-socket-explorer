//
//  TJPReconnectPolicy.m
//  iOS-Network-Stack-Dive
//
//  Created by 唐佳鹏 on 2025/3/21.
//

#import "TJPReconnectPolicy.h"
#import <Reachability/Reachability.h>
#import <os/lock.h>

#import "TJPNetworkCoordinator.h"
#import "TJPNetworkDefine.h"


static const NSTimeInterval kMaxReconnectDelay = 30;


@interface TJPReconnectPolicy ()

@property (nonatomic, strong) dispatch_block_t currentRetryTask;

@end

@implementation TJPReconnectPolicy {
    // 当前尝试次数（原子访问）
    NSInteger _currentAttempt;
    os_unfair_lock _attemptLock;
    // 网络任务的QoS级别
    dispatch_qos_class_t _qosClass;
}

- (instancetype)initWithMaxAttempst:(NSInteger)attempts baseDelay:(NSTimeInterval)delay qos:(TJPNetworkQoS)qos delegate:(id<TJPReconnectPolicyDelegate>)delegate {
    if (self = [super init]) {
        _maxAttempts = attempts;
        _baseDelay = delay;
        _qosClass = [self qosClassFromEnum:qos];
        _delegate = delegate;
        _currentAttempt = 0;
        _attemptLock = OS_UNFAIR_LOCK_INIT;
    }
    return self;
}

- (dispatch_qos_class_t)qosClassFromEnum:(TJPNetworkQoS)qos {
    switch (qos) {
        case TJPNetworkQoSUserInitiated: return QOS_CLASS_USER_INITIATED;
        case TJPNetworkQoSBackground: return QOS_CLASS_BACKGROUND;
        default: return QOS_CLASS_DEFAULT;
    }
}

- (void)attemptConnectionWithBlock:(dispatch_block_t)connectionBlock {
    // 在开始重连前检查会话当前状态
    if (self.delegate && [self.delegate respondsToSelector:@selector(getCurrentConnectionState)]) {
        NSString *currentState = [self.delegate getCurrentConnectionState];
        if ([currentState isEqualToString:TJPConnectStateConnected] ||
            [currentState isEqualToString:TJPConnectStateConnecting]) {
            TJPLOG_INFO(@"会话已在连接状态(%@)，不需要重连", currentState);
            return;
        }
    }

    os_unfair_lock_lock(&_attemptLock);
    NSInteger currentAttempt = _currentAttempt;
    os_unfair_lock_unlock(&_attemptLock);

    TJPLOG_INFO(@"开始连接尝试，当前尝试次数%ld/%ld", (long)currentAttempt, (long)_maxAttempts);
    // 如果超过最大重试次数 停止重试
    if (currentAttempt >= _maxAttempts) {
        TJPLOG_ERROR(@"已达到最大重试次数%ld/%ld，停止重试", (long)currentAttempt, (long)_maxAttempts);
        [self notifyReachMaxAttempts];
        return;
    }

    // 指数退避+随机延迟的方式 避免服务器惊群效应
    NSTimeInterval delay = [self calculateDelay];

    // 在指定的QoS级别的全局队列中调度重试任务
    dispatch_queue_t queue = dispatch_get_global_queue(_qosClass, 0);

    self.currentRetryTask = dispatch_block_create(DISPATCH_BLOCK_INHERIT_QOS_CLASS, ^{
        // 检查网络是否真的可达
        if ([[TJPNetworkCoordinator shared].reachability currentReachabilityStatus] != NotReachable) {
            TJPLOG_INFO(@"网络状态可达，执行连接块");
            if (connectionBlock) connectionBlock();
            os_unfair_lock_lock(&self->_attemptLock);
            self->_currentAttempt++;
            TJPLOG_INFO(@"当前尝试次数更新为%ld", (long)self->_currentAttempt);
            os_unfair_lock_unlock(&self->_attemptLock);
        } else {
            TJPLOG_INFO(@"网络不可达，跳过本次重连");
            // 网络不可达时也计数一次，避免绕过最大重试上限
            os_unfair_lock_lock(&self->_attemptLock);
            self->_currentAttempt++;
            TJPLOG_INFO(@"网络不可达分支计数，当前尝试次数更新为%ld", (long)self->_currentAttempt);
            os_unfair_lock_unlock(&self->_attemptLock);
            // 延迟再次尝试
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), queue, ^{
                [self attemptConnectionWithBlock:connectionBlock];
            });
        }
    });

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), queue, self.currentRetryTask);

}

- (NSTimeInterval)calculateDelay {
    // 使用更标准的指数退避公式: 基础延迟 * (2^尝试次数) + 随机扰动
    os_unfair_lock_lock(&_attemptLock);
    NSInteger currentAttempt = _currentAttempt;
    os_unfair_lock_unlock(&_attemptLock);

    double randomJitter = ((double)arc4random_uniform(1000)) / 1000.0; // 0-1的随机数
    NSTimeInterval delay = _baseDelay * pow(2, currentAttempt) + randomJitter;

    // 设置上限
    return MIN(delay, kMaxReconnectDelay);
}

- (void)reset {
    os_unfair_lock_lock(&_attemptLock);
    _currentAttempt = 0;
    os_unfair_lock_unlock(&_attemptLock);
}

- (void)notifyReachMaxAttempts {
    TJPLOG_INFO(@"已达到最大重连次数: %ld", (long)_maxAttempts);
    if (self.delegate && [self.delegate respondsToSelector:@selector(reconnectPolicyDidReachMaxAttempts:)]) {
        [self.delegate reconnectPolicyDidReachMaxAttempts:self];
    }
}

- (void)stopRetrying {
    // 停止当前的重试任务
    if (self.currentRetryTask) {
        dispatch_block_cancel(self.currentRetryTask);
        self.currentRetryTask = nil;
        TJPLOG_INFO(@"停止当前重试任务");
    }

    TJPLOG_INFO(@"重试操作已停止");
}


#pragma mark - 单元测试
- (dispatch_qos_class_t)qosClass {
    return _qosClass;
}


@end
