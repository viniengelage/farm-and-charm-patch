package net.satisfy.farm_and_charm.neoforge.core.mixin;

import net.minecraft.core.component.DataComponents;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Rarity;
import net.minecraft.world.item.component.CustomData;
import net.satisfy.farm_and_charm.core.registry.ObjectRegistry;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Shadow;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

@Mixin(ItemStack.class)
public abstract class ItemStackMixin {

    @Shadow
    public abstract Item getItem();

    @Inject(method = "getRarity", at = @At("RETURN"), cancellable = true)
    private void farm_and_charm$modifyRarity(CallbackInfoReturnable<Rarity> cir) {
        // FIX: Guard against NPE/crash during mod initialization.
        // When mods like Create Aeronautics call getRarity() on items during their own
        // init phase, CHICKEN_COOP_ITEM may not be registered yet. Without this guard,
        // .get() throws or returns null, causing a crash.
        Item chickenCoopItem;
        try {
            chickenCoopItem = ObjectRegistry.CHICKEN_COOP_ITEM.get();
        } catch (Exception e) {
            return;
        }
        if (chickenCoopItem == null) return;

        // FIX: Use 'this' (the actual ItemStack being queried) instead of
        // getDefaultInstance(), which always returns a clean stack with no NBT/components,
        // making the BlockEntityTag check below always false.
        ItemStack self = (ItemStack) (Object) this;
        if (self.is(chickenCoopItem)) {
            CustomData data = self.getOrDefault(DataComponents.BLOCK_ENTITY_DATA, CustomData.EMPTY);
            if (data.copyTag() != null && data.contains("BlockEntityTag")) {
                cir.setReturnValue(Rarity.COMMON);
            }
        }
    }
}
