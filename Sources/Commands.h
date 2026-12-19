#import <Foundation/Foundation.h>
#include "DeskState.hpp"
#include <optional>

struct Command { Context context; int minutes; };
std::optional<Command> understand(NSString *input);
NSString *contextName(Context context);
NSString *actionName(Action action);

